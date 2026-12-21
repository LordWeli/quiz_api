# Spec 05 - Create user and start an attempt

## Objective
Let a client register a user, then start a new attempt of a quiz for that user and receive the questions to answer, without the answer key.

There is no authentication in this project. The `user_id` comes in the request, and this is a conscious decision: the statement does not ask for authentication.

## Contract

### POST /users

```json
{ "user": { "name": "Ana Souza", "email": "ana@example.com" } }
```

Success, 201 Created:

```json
{ "id": 1, "name": "Ana Souza", "email": "ana@example.com" }
```

### POST /quizzes/:quiz_id/attempts

```json
{ "user_id": 1 }
```

Success, 201 Created, with a `Location` header pointing to `/attempts/:id`:

```json
{
  "id": 7,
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

The `questions` part is exactly the shape of `GET /quizzes/:id` from spec 03. Reuse its serializers.

## Rules
- Never expose `correct` or `explanation` here. Use the same allowlist serializers as spec 03.
- `Attempts::Start` is a service that receives the user and the quiz and creates the attempt with `started_at` set to the current time. Score fields and `notification_status` stay null.
- Every call creates a new attempt. A retake never touches or reuses a previous attempt. An attempt that is never submitted stays open with `finished_at` null.
- The user is loaded with `find`, and the quiz as well. Missing records become 404.
- User email is normalized to lowercase and must be unique, case-insensitively.
- Thin controllers: `UsersController#create` and `AttemptsController#create` only permit params, call the service or model and render.

## Errors
Same format as specs 03 and 04.

- **400** `bad_request`: `user` root key missing on `POST /users`, or `user_id` missing on `POST /quizzes/:quiz_id/attempts`.
- **404** `not_found`: unknown user or unknown quiz, with a message that says which one.
- **422** `validation_failed`: missing name, invalid email format, or an email already taken, listed by path.

## Tests (RSpec, FactoryBot, no helper methods inside specs)
- Request spec for `POST /users`: 201 with exactly the keys `id`, `name`, `email`; 422 for a duplicate email (including different case), an invalid format and a missing name; 400 for a missing root key.
- Request spec for starting an attempt:
  - 201 with exactly the documented keys and the `Location` header
  - `started_at` present, and the raw body has no `"correct"` or `"explanation"` key
  - questions ordered by `position`
  - 404 for an unknown user and for an unknown quiz, 400 for a missing `user_id`
  - two requests for the same user and quiz create two attempts, and the first one is unchanged
- Service spec for `Attempts::Start`: creates the attempt with `started_at`, null score fields and null `notification_status`, and does not change other attempts.
- Serializer spec with `build_stubbed` records: the response has exactly the allowed keys.
- Controller rendering with the service mocked to return an attempt, so the 201 rendering is tested without running the whole flow.
- Small data, and the cleaner resets the database after each example.

## Out of scope
- Authentication and authorization
- Submitting answers and scoring (spec 07)
- Showing an attempt (spec 08)
- Closing or expiring abandoned attempts. Statistics will count finished attempts only, decided in spec 10.
- Updating or deleting users, and `GET /users/:id`

## Done when
- A user can be created, and an attempt can be started for that user and a quiz, with no answer key in the response.
- `bundle exec rspec` is green for this spec, then move to spec 06.
