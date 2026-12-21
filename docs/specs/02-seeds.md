# Spec 02 - Seeds

## Objective
Preload the database so the API is usable right after setup: at least 2 quizzes with 5 or more questions each, about AI development concepts. Quizzes do not depend on any user, so no users are seeded.

## Data
- **Quiz 1:** about AI development fundamentals (for example prompts, tokens, context windows, hallucinations, temperature).
- **Quiz 2:** about LLM applications and agents (for example RAG, embeddings, tool use, agent loops, evaluation).
- **Each quiz:** at least 5 questions, with `position` 1 to N.
- **Each question:** a statement, a non-empty `explanation`, and 4 options with exactly one `correct: true`.
- The correct option must not always be in the same position. Vary it across questions.
- Content must be factually accurate. I will review it before moving on.

## Rules
- The seeds live in `db/seeds.rb`, with the data described as a plain Ruby structure and one loop that creates it.
- Idempotent: running `bin/rails db:seed` twice must not create duplicates. Use `find_or_create_by!` keyed on quiz title, question position and option body.
- Run inside a transaction, so a failure leaves nothing half created.
- No randomness and no attempts or answers in the seeds.

## Errors
- Any invalid record raises with `create!`, so a broken seed fails loudly.

## Tests (RSpec, FactoryBot not needed here, no helper methods inside specs)
- Loading `db/seeds.rb` creates at least 2 quizzes, and each has 5 or more questions.
- Every question has an explanation, at least 3 options and exactly one correct option.
- Loading the seeds twice leaves the same record counts.
- No users are created by the seeds.
- The database is cleaned after each example, so the seed data does not leak into other specs.

## Out of scope
- Seeding users, attempts, answers or notification data
- Large or random datasets
- Seeds for production

## Done when
- `bin/rails db:seed` runs twice with no errors and no duplicates.
- `bundle exec rspec` is green for this spec, then move to spec 03.
