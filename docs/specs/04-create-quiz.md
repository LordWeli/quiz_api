# Spec 04 - Create quiz

## Objective
Let a client create a new quiz with its questions, options, correct answers and explanations in a single request. Invalid quizzes must be rejected as a whole, never half saved.

## Contract

### POST /quizzes

```json
{
  "quiz": {
    "title": "AI Development Fundamentals",
    "description": "Basic concepts",
    "questions": [
      {
        "body": "What is a token?",
        "explanation": "A token is a chunk of text the model reads and writes.",
        "options": [
          { "body": "A chunk of text", "correct": true },
          { "body": "A GPU instruction", "correct": false },
          { "body": "A database row", "correct": false }
        ]
      }
    ]
  }
}
```

- `position` is not sent. It comes from the order of the questions in the array (1 to N).
- `correct` is optional on an option and defaults to `false`.

### Success: 201 Created
- `Location` header pointing to `/quizzes/:id`.
- Body in the same shape as `GET /quizzes/:id` from spec 03, so it never includes `correct` or `explanation`. The creator already has them, and the response stays one safe representation.

## Rules
- Business rules live in a service, `Quizzes::Create`. The controller only permits params, calls it and renders the result.
- Strong params with an allowlist for the nested structure. Any other key (`id`, `position`, and so on) is ignored.
- Validation of the whole graph before anything is saved:
  - `title` present
  - at least 1 question, at most 50
  - each question has `body` and `explanation` present
  - each question has 2 to 6 options
  - each option has a `body` present
  - each question has exactly one option with `correct: true`
- Everything is saved in one transaction. If anything fails, nothing is created.
- The service returns a result object (success flag, quiz, errors), and does not raise for validation problems.

## Errors
Same format as spec 03.

- **422** `validation_failed`, with the problems listed by path:

```json
{
  "error": {
    "code": "validation_failed",
    "message": "Quiz is invalid",
    "details": [
      { "path": "questions[1].options", "message": "must have exactly one correct option" }
    ]
  }
}
```

- **400** `bad_request` when the `quiz` key is missing or the JSON is malformed.

## Tests (RSpec, FactoryBot, no helper methods inside specs)
- Service spec with plain hashes as input:
  - valid input creates the quiz, all questions and options, with positions 1 to N in array order
  - each invalid case is rejected and reports the right path: no title, no questions, too many questions, missing explanation, fewer than 2 options, more than 6, zero correct, two correct
  - after any failure the record counts are unchanged (atomicity)
- Request spec for the happy path: 201, `Location`, the response shape equals the `show` shape, and the raw body has no `"correct"` or `"explanation"` key.
- Request spec for 422 with the error format and the paths, and for 400 with a missing root key.
- Params contract: extra keys such as `id` and `position` are ignored.
- Controller rendering with the service mocked to return a success or a failure result, so the 201 and 422 rendering is tested without running the whole flow.
- Small data, and the cleaner resets the database after each example.

## Out of scope
- Editing or deleting quizzes
- Quiz ownership and authentication
- Rejecting duplicate titles or option texts
- Images or rich text in questions

## Done when
- A valid payload creates the full quiz and an invalid one creates nothing.
- `bundle exec rspec` is green for this spec, then move to spec 05.
