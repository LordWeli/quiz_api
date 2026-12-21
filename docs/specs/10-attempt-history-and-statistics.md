# Spec 10 - Attempt history and statistics

> Changed by spec 11: the requests also need the `user_id` of the user who is asking.

## Objective
Let a client see a user's finished attempts, and aggregate statistics such as the total number of attempts and the average score. Retaking a quiz creates a new attempt, so every retake shows up on its own and no previous attempt is erased.

Both endpoints are actions of `UsersController`, kept together for speed. Splitting them out later would not change any route.

## Contract

### GET /users/:id/attempts
Query params: `quiz_id` (optional filter), `page` (default 1), `per_page` (default 20, max 100).

Only finished attempts, newest first (`finished_at` descending, then `id` descending).

```json
{
  "data": [
    {
      "id": 7,
      "quiz": { "id": 1, "title": "AI Development Fundamentals" },
      "started_at": "2026-12-21T19:50:00Z",
      "finished_at": "2026-12-21T19:58:00Z",
      "score": { "correct": 4, "total": 5, "percentage": 80.0 },
      "performance_message": "Excellent! You know this topic well.",
      "notification_status": "sent"
    }
  ],
  "meta": { "page": 1, "per_page": 20, "total": 3 }
}
```

The detail of one attempt is `GET /attempts/:id` from spec 08, so this list carries no per-question results.

### GET /users/:id/stats
Query param: `quiz_id` (optional filter).

```json
{
  "user_id": 1,
  "total_attempts": 3,
  "average_percentage": 80.0,
  "best_percentage": 100.0,
  "by_quiz": [
    { "quiz_id": 1, "title": "AI Development Fundamentals", "attempts": 2, "average_percentage": 70.0 }
  ]
}
```

With no finished attempts: `total_attempts` is 0, `average_percentage` and `best_percentage` are `null`, and `by_quiz` is `[]`.

## Rules
- Only finished attempts count, in the history and in the statistics. Open attempts are ignored.
- The average is the mean of each attempt's percentage, not total correct divided by total questions. Example: 1 of 1 (100%) and 1 of 4 (25%) average 62.5, not 40.0.
- Compute the statistics in the database with aggregate queries (count, avg, max, grouped by quiz), without loading every attempt into memory. Round to 1 decimal at the end.
- The percentage meaning must match spec 06. Add a test that proves they agree.
- `Users::Stats` is a small service that returns the stats hash. The controller only finds the user, calls it and renders.
- Use explicit serializers, and preload the quiz in the history so there is no N+1.
- Check with `EXPLAIN` that the user queries use an index. If not, add one on `(user_id, finished_at)`.
- Retakes are independent: each attempt appears separately, with its own score.
- An unknown `quiz_id` filter simply returns an empty result.

## Errors
Same format as the previous specs.

- **404** `not_found`: unknown user.

## Tests (RSpec, FactoryBot, no helper methods inside specs)
- Request spec for the history:
  - a user with 3 attempts on the same quiz sees 3 items, newest first, each with its own score
  - open attempts and other users' attempts are not listed
  - `quiz_id` filters, and an unknown `quiz_id` returns an empty list
  - pagination meta and the `per_page` cap
  - exact keys at every level, nothing extra
  - 404 for an unknown user
- Service spec for `Users::Stats` with real logic:
  - known numbers (for example 80%, 60% and 100%) give a total of 3, an average of 80.0 and a best of 100.0
  - the per-attempt average case (1 of 1 and 1 of 4) gives 62.5
  - retakes of the same quiz count separately, and `by_quiz` groups them
  - open attempts are ignored
  - no attempts gives 0, `null`, `null` and an empty `by_quiz`
  - the percentages agree with `Attempt#percentage` from spec 06 for the same data
- Request spec for the stats: exact keys, the `quiz_id` filter, and 404.
- Serializer specs with `build_stubbed` records: exact allowed keys.
- Controller rendering with `Users::Stats` mocked to return a hash, so the rendering is tested without running the whole flow.
- Small data, and the cleaner resets the database after each example.

## Out of scope
- Authentication, so any client can read any user's history
- Listing open attempts or resuming them
- Leaderboards, comparing users and caching

## Done when
- History and statistics are correct across retakes, open attempts never count, and no previous attempt is lost.
- `bundle exec rspec` is green for this spec. Then run the whole suite and do the final checks: seeds, the manual checks of specs 07 and 09, the README and the `.chat-history/log.md` file in the zip.
