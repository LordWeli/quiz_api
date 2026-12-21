# Spec 03 - List and show quizzes

## Objective
Let a client browse the available quizzes and view one quiz with its questions and options. The answer key must never be exposed here.

## Contract

### GET /quizzes
Query params: `page` (default 1), `per_page` (default 20, max 100).

```json
{
  "data": [
    { "id": 1, "title": "AI Development Fundamentals", "description": "...", "questions_count": 5 }
  ],
  "meta": { "page": 1, "per_page": 20, "total": 2 }
}
```

### GET /quizzes/:id
Questions ordered by `position`, options ordered by `id`.

```json
{
  "id": 1,
  "title": "AI Development Fundamentals",
  "description": "...",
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

Option ids are included because the client sends them back when answering.

## Rules
- Never expose `correct` or `explanation`, on any level of the response.
- Use explicit serializers with an allowlist of fields (quiz summary, quiz, question, option). Never `render json:` a model or use `as_json`, so a new column cannot leak by accident.
- No N+1 queries: `questions_count` comes from a single grouped query, and `show` eager loads questions and options.
- Thin controller: `QuizzesController#index` and `#show` only parse params, query and render.
- Option order must be stable. Do not shuffle.

## Errors
Every error uses the same format:

```json
{ "error": { "code": "not_found", "message": "Quiz not found" } }
```

- Unknown quiz id: 404 `not_found`.
- Invalid or non-numeric `page` and `per_page`: fall back to the defaults. `per_page` above 100 is capped at 100.

## Tests (RSpec, FactoryBot, no helper methods inside specs)
- Serializer specs with `build_stubbed` records, no database: each serializer returns exactly the allowed keys, nothing more.
- Request spec for `index`: returns the quizzes, `questions_count` is correct, `meta` is correct, `per_page` is capped, an empty list returns `data: []`.
- Request spec for `show`: exact key set at quiz, question and option level, questions ordered by `position`.
- Answer key: the raw response body of `show` and `index` does not match `"correct"` or `"explanation"` as a key.
- Request spec for the 404 and its error format.
- Keep the data small (a few records per example), and let the cleaner reset the database after each one.

## Out of scope
- Creating quizzes (spec 04)
- Attempts and answers
- Search, filters, sorting and caching

## Done when
- Both endpoints respond as shown, with no answer key anywhere.
- `bundle exec rspec` is green for this spec, then move to spec 04.
