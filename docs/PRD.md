# PRD: Quiz API

Status: product decisions confirmed; specs 01 to 11 implemented
Date: 2026-12-21

## 1. Objective

A REST API where a user takes a quiz, gets feedback on every question when they submit it, and follows their progress across attempts.

## 2. Scope

**In scope**

- List quizzes and read their questions
- Start an attempt and submit all its answers in one request
- Score and feedback per question after submitting
- Attempt history of a user, and statistics based on finished attempts
- Asynchronous result notification, with email delivery mocked
- Endpoints to create users and quizzes (with questions and options)

**Out of scope**

- Authentication and authorization. The client sends `user_id`, and the API trusts it. A user only reaches their own attempts, but a client can still send the ID of another user on purpose. The API must not be exposed publicly in this state.
- Front end
- Saving answers one at a time, or changing them after submitting
- Sending real email

## 3. User stories

1. As a user, I see the available quizzes so I can choose one.
2. As a user, I start a new attempt at a quiz whenever I want, including retakes.
3. As a user, I submit all my answers at once and see my score, the correct options and the explanations.
4. As a user, I open one of my attempts again and see its result.
5. As a user, I see my past attempts and how my scores progress.
6. As a user, I am notified of my result without waiting for the email to be sent.

## 4. Data model

| Model | Attributes | Constraints |
| --- | --- | --- |
| User | `name`, `email` | both required; `email` unique, case-insensitive |
| Quiz | `title`, `description` | `title` required |
| Question | `quiz_id`, `body`, `explanation`, `position` | `body` required; `position` unique per quiz |
| Option | `question_id`, `body`, `correct` | `body` required; exactly one correct option per question |
| Attempt | `user_id`, `quiz_id`, `started_at`, `finished_at`, `correct_count`, `total_questions`, `notification_status` | `started_at` required; a user can have any number of attempts at the same quiz, open or finished |
| Answer | `attempt_id`, `question_id`, `option_id` | one per question in an attempt; the question belongs to the quiz, the option to the question |

The full definition is in `docs/specs/01-data-model.md`. Uniqueness rules and foreign keys are enforced by the database.

An attempt is **open** while `finished_at` is null, and **finished** after that. A finished attempt never reopens. Every start creates a new attempt: an existing one is never reused, resumed by a new start or overwritten. An attempt that is never submitted stays open.

`notification_status` is null while the attempt is open, then:

| Value | Meaning |
| --- | --- |
| `pending` | attempt finished, notification not delivered yet, or it could not be enqueued |
| `sent` | mocked delivery succeeded |
| `failed` | the job failed: delivery failed on every attempt, or an unexpected error happened |

## 5. Endpoints

JSON only, with no path prefix.

The API has three controllers. There is no controller for answers: they are part of an attempt.

| Controller | Method and path | Purpose | Success | Spec |
| --- | --- | --- | --- | --- |
| `QuizzesController` | `GET /quizzes` | List quizzes with question count, paginated (`page`, `per_page`) | 200 | 03 |
| `QuizzesController` | `GET /quizzes/:id` | Quiz with questions (by `position`) and options | 200 | 03 |
| `QuizzesController` | `POST /quizzes` | Create a quiz with its questions and options | 201 | 04 |
| `UsersController` | `POST /users` | Create a user; body: `user` with `name` and `email` | 201 | 05 |
| `UsersController` | `GET /users/:id/attempts` | Finished attempts, newest first, paginated; needs `user_id`, optional `quiz_id` | 200 | 10 |
| `UsersController` | `GET /users/:id/stats` | Total, average and best percentage, and totals by quiz; needs `user_id`, optional `quiz_id` | 200 | 10 |
| `AttemptsController` | `POST /quizzes/:quiz_id/attempts` | Start a new attempt and get its questions; body: `user_id` | 201 | 05 |
| `AttemptsController` | `POST /attempts/:id/submit` | Submit all answers, score them and return feedback; body: `user_id` and `answers` | 200 | 07 |
| `AttemptsController` | `GET /attempts/:id` | Show an attempt; includes the feedback only if finished; needs `user_id` | 200 | 08 |

`GET /attempts/:id` returns the same shape as the start response while `status` is `in_progress`, and the same shape as the submit response once it is `finished`.

### Submit answers

Request, with question 2 left unanswered:

```json
{ "user_id": 1, "answers": [{ "question_id": 1, "option_id": 3 }] }
```

Response:

```json
{
  "id": 10,
  "status": "finished",
  "quiz": { "id": 1, "title": "HTTP basics" },
  "user_id": 1,
  "started_at": "2026-12-21T19:00:00Z",
  "finished_at": "2026-12-21T19:05:00Z",
  "score": { "correct": 1, "total": 2, "percentage": 50.0 },
  "performance_message": "Good result! You are on the right track.",
  "notification_status": "pending",
  "results": [
    {
      "question_id": 1,
      "position": 1,
      "body": "What does REST stand for?",
      "selected_option_id": 3,
      "correct_option_id": 3,
      "correct": true,
      "explanation": "Representational State Transfer."
    },
    {
      "question_id": 2,
      "position": 2,
      "body": "Which status code means Created?",
      "selected_option_id": null,
      "correct_option_id": 6,
      "correct": false,
      "explanation": "201 means a resource was created."
    }
  ]
}
```

### Errors

```json
{ "error": { "code": "already_finished", "message": "Attempt was already submitted" } }
```

| Status | When |
| --- | --- |
| 400 | A required parameter is missing |
| 404 | The quiz, attempt or user does not exist, or the attempt or user is not of the user who is asking |
| 409 | Submitting a finished attempt |
| 422 | The quiz or user to create is invalid (`validation_failed`, with `details` by path), or a submitted answer is: the question is not in the quiz, is repeated, or the option does not belong to it |

## 6. Business rules

1. **No early answers.** `correct`, `correct_option_id` and `explanation` are never returned before the attempt is finished, in any endpoint, nested object or error. `GET /quizzes/:id` never returns them.
2. **Email never blocks finishing.** Submitting finishes the attempt. It is scored and saved first, and the notification is enqueued after that transaction commits. If enqueueing fails, the error is logged, the request still returns 200 and `notification_status` stays `pending`.
3. `total_questions` is saved when the attempt finishes, and is null until then. Unanswered questions count as wrong.
4. An attempt can be submitted with unanswered questions. If any answer is invalid, nothing is saved and the attempt stays open.
5. An attempt is submitted only once. A second submission gets 409, does not score again and does not send a second notification. The result stays available in `GET /attempts/:id`.
6. Submitting locks the attempt, so two simultaneous submissions cannot both be accepted.
7. The history and the statistics count finished attempts only. The average is the mean of the percentage of each attempt.
8. A user can start a new attempt at the same quiz at any time, even with another one open. Earlier attempts are kept unchanged.
9. A user can only see and submit their own attempts. Another user's attempts, history and statistics return 404, like an id that does not exist.

## 7. Notification

- A Solid Queue job calls a notification service, which builds the result email and simulates delivery. No SMTP connection is made.
- The job tries 5 times, with longer waits each time, then sets `failed`. On success it sets `sent`.
- A job for an attempt already marked `sent` does nothing.
- Known limit: if enqueueing fails, or the process dies before it, the status stays `pending`. There is no automatic recovery in this version.

## 8. Acceptance criteria

- [x] Every endpoint has request specs for valid input, invalid input and the returned JSON.
- [x] Specs prove that `correct`, `correct_option_id` and `explanation` are absent from every response before finishing.
- [x] A spec makes enqueueing raise an error, and finishing still returns 200 with the attempt saved.
- [x] A spec makes delivery fail on every try; the status becomes `failed` and the result is unchanged.
- [x] Submitting twice returns 409 the second time and enqueues one notification.
- [x] `db/seeds.rb` creates enough data to try the full flow, and can run more than once.
- [x] `bundle exec rspec`, `bin/rubocop` and `bin/brakeman` pass.

## 9. Delivery steps

The project owner defines the specs. A step starts only when its specs are defined, and the whole suite must pass before the next step starts.

- [x] Spec 01: data model
- [x] Spec 02: seeds
- [x] Spec 03: list and show quizzes
- [x] Spec 04: create quiz
- [x] Spec 05: create user and start an attempt
- [x] Spec 06: percentage and performance message
- [x] Spec 07: submit answers
- [x] Spec 08: show an attempt
- [x] Spec 09: notification job and mocked delivery
- [x] Spec 10: attempt history and statistics
- [x] Spec 11: attempt ownership

## 10. Decisions

Confirmed on 2026-12-21.

1. Users and quizzes have creation endpoints.
2. Each question has exactly one correct option.
3. A user can retake a quiz without limit.
4. Feedback is given only at the end, not after each answer.
5. Starting a quiz always creates a new attempt, as in spec 01. This replaces the earlier idea of resuming the open one.
6. The API has three controllers: `QuizzesController`, `UsersController` and `AttemptsController`. All answers are submitted in one request, so there is no progress inside an open attempt.
