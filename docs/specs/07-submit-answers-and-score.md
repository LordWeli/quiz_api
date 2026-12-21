# Spec 07 - Submit answers and score

> Changed by spec 11: the requests also need the `user_id` of the user who is asking.

## Objective
Receive the answers of an attempt, validate them, score them on the server, finish the attempt and return the full result: overall score, per-question breakdown with explanations, and the performance message. This is the core of the project, and the scoring must be verified by hand.

## Contract

### POST /attempts/:id/submit

```json
{
  "answers": [
    { "question_id": 10, "option_id": 100 },
    { "question_id": 11, "option_id": 105 }
  ]
}
```

Success, 200 OK:

```json
{
  "id": 7,
  "quiz": { "id": 1, "title": "AI Development Fundamentals" },
  "user_id": 1,
  "started_at": "2026-12-21T19:50:00Z",
  "finished_at": "2026-12-21T19:58:00Z",
  "score": { "correct": 4, "total": 5, "percentage": 80.0 },
  "performance_message": "Excellent! You know this topic well.",
  "notification_status": "pending",
  "results": [
    {
      "question_id": 10,
      "position": 1,
      "body": "What is a token?",
      "selected_option_id": 100,
      "correct_option_id": 100,
      "correct": true,
      "explanation": "A token is a chunk of text the model reads and writes."
    }
  ]
}
```

- `results` has one entry per question of the quiz, ordered by `position`.
- A question without an answer has `selected_option_id: null` and `correct: false`.
- This result shape is defined here as `AttemptResultSerializer` and is reused by spec 08.

## Rules
- Business logic lives in a service, `Attempts::Finish`. The controller only permits params, calls it and renders the result.
- Correctness comes from `options.correct` in the database. The client never sends or decides it.
- Unanswered questions are allowed and count as incorrect. `total` is always the number of questions in the quiz, never the number of answers sent. `answers: []` is valid and scores 0.
- Validate every answer before saving anything:
  - the `question_id` belongs to the attempt's quiz
  - the `option_id` belongs to that question
  - no question appears twice
- Everything happens in one transaction: create the answers, set `correct_count`, `total_questions`, `finished_at` and `notification_status: "pending"`. If anything fails, nothing is saved and the attempt stays open.
- Lock the attempt row inside the transaction, so two concurrent submits cannot both finish it. The second one gets 409.
- Load the options in one query (no N+1 while scoring).
- Use the percentage and message methods from spec 06. Do not recalculate them here.
- Sending the e-mail is not part of this spec. Spec 09 adds the job, enqueued after the transaction commits. Leave one clearly marked place for it.

## Errors
Same format as the previous specs.

- **400** `bad_request`: `answers` is missing or is not an array.
- **404** `not_found`: unknown attempt.
- **409** `already_finished`: the attempt was already submitted. Nothing changes.
- **422** `validation_failed`, with the problems listed by path, for example:
  - `answers[0].question_id`: does not belong to this quiz
  - `answers[1].option_id`: does not belong to the question
  - `answers[2].question_id`: appears more than once

## Tests (RSpec, FactoryBot, no helper methods inside specs)
- Service spec for `Attempts::Finish`, with real scoring logic (no mock of the score):
  - all correct (for example 5 of 5), all wrong (0 of 5), and a mix (for example 3 of 5)
  - partial answers: unanswered questions count as incorrect and `total` stays the quiz size
  - `answers: []` gives 0 of N
  - `correct_count` matches the `correct` flags in the database, whatever the client sends
  - sets `finished_at` (freeze the time), `total_questions` and `notification_status: "pending"`
  - creates one answer per submitted question
- Validation cases in the service spec: option from another question, question from another quiz, duplicate question, unknown ids. Each one returns the right error path, creates no answers and leaves the attempt unfinished.
- Already finished: a second submit returns `already_finished` and the answers and score do not change.
- The total stays frozen: adding a question to the quiz after the submit does not change the stored result.
- Request spec: the happy path returns exactly the documented keys at every level and no extra fields, with the right numbers and the message from spec 06; plus 400, 404, 409 and 422 with the error format.
- Controller rendering with `Attempts::Finish` mocked to return a success or a failure result, so rendering is tested without running the whole flow.
- Small data, and the cleaner resets the database after each example.

## Manual check (on the recording)
Start an attempt on a seeded quiz, then submit known answers with curl: all correct, all wrong, and a mix. Compare the numbers against the seed data by hand. Submit again to see the 409. Do not trust the generated tests alone.

## Out of scope
- The e-mail itself and its status changes (spec 09)
- Showing a finished attempt later (spec 08)
- Time limits, drafts and editing answers after the submit

## Done when
- The result is correct for all, none and some answers, and a second submit is rejected.
- `bundle exec rspec` is green for this spec, then move to spec 08.
