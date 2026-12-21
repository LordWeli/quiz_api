# Quiz API

A REST API to take quizzes about AI development. A user starts an attempt, submits all the answers in one request, and gets the score and an explanation for every question. The result is also sent by e-mail in the background, with a mocked delivery.

A user can only see and submit their own attempts: each request says who is asking with `user_id`, and the attempts of another user return 404. There is no authentication, so the API trusts that `user_id`, and a client can send the id of another user on purpose. Do not expose this API publicly.

## Stack

- Ruby 3.3.14 and Rails 8.1 in API mode
- PostgreSQL
- Solid Queue for background jobs, stored in the primary database
- Alba for JSON
- RSpec, FactoryBot and DatabaseCleaner

## Setup

PostgreSQL must be running, and your system user must be able to create databases. Otherwise, set `DATABASE_URL`.

```bash
bin/setup --skip-server
```

This installs the gems, creates the databases and loads two quizzes. `bin/rails db:seed` can run again without creating duplicates.

## Run

Use two terminals:

```bash
bin/dev    # API at http://localhost:3000
bin/jobs   # background worker, which sends the result e-mails
```

Without `bin/jobs` the API still works, but notifications stay `pending`.

## Endpoints

| Method and path | Purpose |
| --- | --- |
| `GET /quizzes` | List quizzes (`page`, `per_page`) |
| `GET /quizzes/:id` | One quiz with its questions and options |
| `POST /quizzes` | Create a quiz with its questions and options |
| `POST /users` | Create a user |
| `GET /users/:id/attempts` | Finished attempts of a user (`user_id`, `quiz_id`, `page`, `per_page`) |
| `GET /users/:id/stats` | Total, average and best percentage (`user_id`, `quiz_id`) |
| `POST /quizzes/:quiz_id/attempts` | Start an attempt |
| `POST /attempts/:id/submit` | Submit the answers and get the result (`user_id`, `answers`) |
| `GET /attempts/:id` | One attempt, with the result only after it is submitted (`user_id`) |

The correct options and the explanations are never returned before the attempt is submitted.

### Example

The ids below are those of a new database.

```bash
curl -H 'Content-Type: application/json' localhost:3000/users \
  -d '{"user": {"name": "Ana Souza", "email": "ana@example.com"}}'

curl -H 'Content-Type: application/json' localhost:3000/quizzes/1/attempts -d '{"user_id": 1}'

curl -H 'Content-Type: application/json' localhost:3000/attempts/1/submit \
  -d '{"user_id": 1, "answers": [{"question_id": 1, "option_id": 2}, {"question_id": 2, "option_id": 8}]}'

curl "localhost:3000/attempts/1?user_id=1"
curl "localhost:3000/users/1/stats?user_id=1"
```

Errors always have the same format:

```json
{ "error": { "code": "not_found", "message": "Quiz not found" } }
```

## Result e-mail

Nothing is really sent. The worker writes the message to `log/development.log` and changes the `notification_status` of the attempt from `pending` to `sent`.

To see a delivery fail, start the worker with these variables. They belong to the worker, not to the web server:

```bash
MOCK_EMAIL_FAIL=true EMAIL_RETRY_WAIT=2 bin/jobs
```

`EMAIL_RETRY_WAIT` is the number of seconds between attempts. Without it, the 5 attempts take about 6 minutes. After the last one, `notification_status` becomes `failed` and the job stays in the `solid_queue_failed_executions` table. The submitted score is never affected.

## Tests and checks

```bash
bundle exec rspec
bin/rubocop
bin/brakeman
```

## Documentation

- `docs/PRD.md`: product requirements and decisions
- `docs/specs/`: the spec of each delivery step
- `.chat-history/log.md`: history of the prompts used to build the project
