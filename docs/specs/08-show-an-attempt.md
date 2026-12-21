# Spec 08 - Show an attempt

> Changed by spec 11: the requests also need the `user_id` of the user who is asking.

## Objective
Let a client fetch one attempt at any time. While the attempt is open it returns only what is needed to answer, with no answer key. After it is finished it returns the full result, including the correct answers and the explanations. This is where the "never leak the answer key" rule is enforced for attempts.

## Contract

### GET /attempts/:id

**In progress** (`finished_at` is null), 200 OK. Same shape as the start response from spec 05, plus `status`:

```json
{
  "id": 7,
  "status": "in_progress",
  "quiz_id": 1,
  "user_id": 1,
  "started_at": "2026-12-21T19:50:00Z",
  "questions": [
    {
      "id": 10,
      "body": "What is a token?",
      "position": 1,
      "options": [
        { "id": 100, "body": "..." },
        { "id": 101, "body": "..." }
      ]
    }
  ]
}
```

**Finished**, 200 OK. Same shape as the submit result from spec 07, plus `status`:

```json
{
  "id": 7,
  "status": "finished",
  "quiz": { "id": 1, "title": "AI Development Fundamentals" },
  "user_id": 1,
  "started_at": "2026-12-21T19:50:00Z",
  "finished_at": "2026-12-21T19:58:00Z",
  "score": { "correct": 4, "total": 5, "percentage": 80.0 },
  "performance_message": "Excellent! You know this topic well.",
  "notification_status": "sent",
  "results": [ { "question_id": 10, "position": 1, "body": "...", "selected_option_id": 100, "correct_option_id": 100, "correct": true, "explanation": "..." } ]
}
```

## Rules
- The server decides which shape to return from `finished_at`. Nothing in the request can change it, and there is no parameter to ask for the answers.
- Add the `status` field to both serializers (`AttemptStartSerializer` from spec 05 and `AttemptResultSerializer` from spec 07), and update their tests.
- Reuse the result builder and serializer from spec 07. Do not duplicate the scoring or the breakdown code.
- Show the stored score (`correct_count`, `total_questions`), never a recalculation.
- `notification_status` is read live, so a client can watch it change from `pending` to `sent` or `failed`.
- Eager load what is needed (questions, options, answers) so the endpoint has no N+1.
- Each attempt is independent. Retakes of the same quiz by the same user each return their own data.
- No service is needed. A thin controller action with a query is enough.

## Errors
- **404** `not_found`: unknown attempt. Same error format as the previous specs.

## Tests (RSpec, FactoryBot, no helper methods inside specs)
- Factory traits for the two states: an attempt in progress, and a finished attempt with answers.
- Request spec, in progress: exact keys, `status` is `in_progress`, no `results`, and the raw body has no `"correct"` or `"explanation"` key.
- Request spec, finished: exact keys, `status` is `finished`, the numbers match the stored score, and `results` carries `correct_option_id` and `explanation` for every question.
- The same attempt before and after it is finished: first no key, then the key. This is the proof for the acceptance criterion.
- `notification_status` shows the stored value (set it to `sent` and `failed` in two examples).
- Retakes: two finished attempts of the same user and quiz with different scores. Each `GET` returns its own score and answers, and neither changes the other.
- 404 with the error format.
- Serializer specs with `build_stubbed`: the in-progress and finished shapes have exactly the allowed keys, including `status`.
- Small data, and the cleaner resets the database after each example.

## Out of scope
- Authorization. Attempt ids can be guessed, and anyone with an id can read the result. This is acceptable because the statement asks for no authentication. A production version would check the owner.
- Editing quizzes after attempts exist. Quizzes cannot be edited here, so reading the current questions is consistent with what was answered.
- Listing attempts (spec 10)

## Done when
- An open attempt never shows the key, a finished one always does, and retakes stay separate.
- `bundle exec rspec` is green for this spec, then move to spec 09.
