# Spec 09 - Asynchronous completion notification

## Objective
When an attempt is finished, send a results e-mail asynchronously. The e-mail service is mocked. The submission must succeed even if the notification fails, and the notification status must be tracked. This is the second item the statement says to verify by hand.

## Setup
Solid Queue is already installed and its tables are migrated. Before starting, check only:
- `config.active_job.queue_adapter = :solid_queue` is set for development and production. Tests use the `:test` adapter.
- The queue tables exist in the database the app is configured to use, and `bin/jobs` starts without errors.
- The README explains how to run the worker (`bin/jobs`).

## Behavior

### E-mail
- `AttemptMailer#result_summary(attempt)` builds the message, sent to the attempt's user.
- Content: user name and e-mail, quiz title, score as correct/total (for example `4/5`), percentage, performance message (spec 06) and completion timestamp (`finished_at`).
- Plain text is enough.

### Mock delivery
- Nothing is really sent. The delivery method only writes the message to the log.
- It can be forced to fail with an environment variable (for example `MOCK_EMAIL_FAIL=true`), raising a specific delivery error, so the failure path can be shown by hand.

### Job
- `SendAttemptResultEmailJob.perform_later(attempt.id)`, enqueued by `Attempts::Finish` after the transaction commits, in the place left in spec 07.
- Idempotent: if the attempt is not finished or is already `sent`, do nothing. Lock the attempt row while checking and updating, so a duplicate job cannot send twice.
- On success: `notification_status` becomes `sent`.
- Retry with `retry_on` for the delivery error, exponential backoff (`:polynomially_longer`) and 5 attempts. Keep the attempts and the wait in constants. The wait must be configurable (for example by environment variable), so the manual check does not take minutes.
- When the attempts are exhausted: `notification_status` becomes `failed`, the error is logged, and the error is re-raised so the job stays in the failed executions table.
- `discard_on ActiveJob::DeserializationError`, in case the record no longer exists.

### Status
`nil` (open) to `pending` (set by spec 07) to `sent` or `failed`. Only the job writes `sent` and `failed`. A `sent` attempt never goes back.

## Rules
- A notification problem must never affect the submission:
  - the job runs after the commit, so the score is saved before any e-mail work
  - if enqueuing itself fails (for example the queue database is down), rescue it, log it, and leave the status as `pending`. The submit still returns 200.
- Nothing is enqueued when the submit is rejected (404, 409, 422).
- Exactly one job per successful submit.
- Pass the id to the job, not the whole record.
- Keep the job small: it calls the mailer and updates the status. The percentage and message come from spec 06.

## Errors
- Notification errors never reach the HTTP client. They show up only in `notification_status`, in the log and in the queue's failed executions.

## Tests (RSpec, FactoryBot, no helper methods inside specs, `:test` queue adapter)
- Mailer spec with `build_stubbed` records: recipient, subject and a body with name, e-mail, quiz title, `4/5`, percentage, performance message and completion time.
- Job spec, mocking only the delivery boundary:
  - success sets `sent`
  - already `sent` means no delivery and no change
  - unfinished attempt means no delivery
  - a delivery error schedules a retry with a wait
  - after the last attempt the status is `failed` and the error is re-raised
  - a missing record is discarded without raising
- Fault tolerance, the key tests, as request specs:
  - the submit returns 200 and the score is stored when delivery is forced to fail
  - the submit returns 200 and the status stays `pending` when `perform_later` is stubbed to raise
- Enqueue rules: exactly one job after a successful submit, with the attempt id, and no job for a 404, 409 or 422.
- Status tracking: `GET /attempts/:id` (spec 08) shows `sent` and `failed` after the job runs.
- Small data, and the cleaner resets the database after each example.

## Manual check (on the recording)
1. Run the worker, submit an attempt and see the e-mail content in the log. The status changes to `sent`.
2. Set `MOCK_EMAIL_FAIL=true` and submit again. See the retries scheduled in the queue tables, then the final status `failed` and the job in the failed executions table. The submit response was 200 the whole time.

## Out of scope
- A real e-mail provider and HTML templates
- Circuit breaker
- A task that re-enqueues attempts stuck in `pending`. It is the next step for a production version.
- Unsubscribe and notification preferences

## Done when
- A finished attempt leads to one asynchronous e-mail, the status ends as `sent` or `failed`, and no notification problem ever breaks a submission.
- `bundle exec rspec` is green for this spec, then move to spec 10.
