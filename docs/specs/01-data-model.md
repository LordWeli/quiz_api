# Spec 01 - Data model: tables, models and relationships

## Objective
Create the six tables, their ActiveRecord models, associations, validations, indexes and foreign keys. No endpoints, no business logic yet.

## Tables

Every table also has `created_at` and `updated_at` (datetime, null: false).

### users
| Column | Type | Constraints |
|---|---|---|
| id | bigint | PK |
| name | string | null: false |
| email | string | null: false, unique index |

### quizzes
| Column | Type | Constraints |
|---|---|---|
| id | bigint | PK |
| title | string | null: false |
| description | text | |

### questions
| Column | Type | Constraints |
|---|---|---|
| id | bigint | PK |
| quiz_id | bigint | null: false, FK to quizzes |
| body | text | null: false (the statement) |
| explanation | text | null: false |
| position | integer | null: false, unique index on (quiz_id, position) |

### options
| Column | Type | Constraints |
|---|---|---|
| id | bigint | PK |
| question_id | bigint | null: false, FK to questions |
| body | string | null: false |
| correct | boolean | null: false, default: false |

Partial unique index on `question_id` where `correct = true`, so the database itself prevents two correct options in the same question.

### attempts
| Column | Type | Constraints |
|---|---|---|
| id | bigint | PK |
| user_id | bigint | null: false, FK to users |
| quiz_id | bigint | null: false, FK to quizzes |
| started_at | datetime | null: false |
| finished_at | datetime | null while in progress |
| correct_count | integer | null until finished |
| total_questions | integer | null until finished |
| notification_status | string | null until finished, then pending / sent / failed |

Index on (user_id, quiz_id, started_at). A retake is always a new row. Never reuse or overwrite an attempt.

### answers
| Column | Type | Constraints |
|---|---|---|
| id | bigint | PK |
| attempt_id | bigint | null: false, FK to attempts |
| question_id | bigint | null: false, FK to questions |
| option_id | bigint | null: false, FK to options |

Unique index on (attempt_id, question_id): one answer per question in an attempt.

## Associations
- User has_many attempts
- Quiz has_many questions (dependent: :destroy), has_many attempts (dependent: :restrict_with_error)
- Question belongs_to quiz, has_many options (dependent: :destroy), has_many answers
- Option belongs_to question, has_many answers
- Attempt belongs_to user, belongs_to quiz, has_many answers
- Answer belongs_to attempt, question and option

## Validations
- User: name and email present, email unique (case-insensitive, normalized to lowercase), basic email format
- Quiz: title present
- Question: body, explanation and position present
- Option: body present
- Attempt: started_at present. `notification_status` is an enum (pending, sent, failed) with string values
- Answer: the option must belong to the question, and the question must belong to the attempt's quiz

## Rules
- Foreign keys and null constraints live in the database, not only in the models.
- The model does not know about scoring or e-mail yet. Those come in later specs.

## Errors
- Invalid records fail validation with ActiveRecord errors. Duplicate answers or two correct options raise `ActiveRecord::RecordNotUnique` at the database level.

## Tests (RSpec, FactoryBot, no helper methods inside specs)
- One factory per model, and every factory builds a valid record.
- Associations: each one resolves in both directions.
- Validations: presence for each required field, email uniqueness (including different case), email format.
- Answer integrity: an option from another question is invalid, and a question from another quiz is invalid.
- Database constraints: a second correct option in the same question raises `RecordNotUnique`, and a second answer for the same attempt and question raises `RecordNotUnique`.
- Use `build_stubbed` where the database is not needed.

## Out of scope
- Exactly-one-correct validation when creating a quiz (spec 04)
- Scoring, performance message and notification logic (specs 06, 07 and 09)
- Seeds (spec 02) and authentication

## Done when
- `bin/rails db:migrate` runs clean and `db/schema.rb` matches this spec.
- `bundle exec rspec` is green for this spec, then move to spec 02.
