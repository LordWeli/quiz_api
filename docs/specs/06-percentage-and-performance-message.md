# Spec 06 - Percentage and performance message

## Objective
Given an attempt's score, calculate the percentage and pick a short performance message that varies with it. This is pure logic with no endpoint. Specs 07, 08 and 09 (submit, result and e-mail) will reuse it.

## Behavior

### Attempt#percentage
- `correct_count * 100.0 / total_questions`, rounded to 1 decimal for display (for example `71.4`).
- `nil` when the attempt is not finished (`correct_count` or `total_questions` is `nil`).
- `0.0` when `total_questions` is zero. Never divide by zero.

### Attempt#performance_message
Bands are defined in one frozen constant on `Attempt`, checked from the highest band to the lowest, and the first match wins.

| Percentage | Message |
|---|---|
| 80 to 100 | Excellent! You know this topic well. |
| 50 to 79 | Good result! You are on the right track. |
| 0 to 49 | Keep studying. Review the explanations and try again. |

- `nil` when the attempt is not finished.
- The band is decided from the exact ratio, not from the rounded percentage. Use integer math (`correct_count * 100 >= minimum * total_questions`). Example: 1999 of 2500 is 79.96%, which displays as `80.0` but still belongs to the middle band.
- Zero total falls in the lowest band.

## Rules
- Logic only. No database access, no I/O, no mocks in its tests.
- One place defines the bands. Nothing else in the code base hardcodes a threshold or a message.
- The messages are plain English strings in the constant. No I18n.

## Errors
- None. Unfinished attempts return `nil`. Nothing raises.

## Tests (RSpec, no helper methods inside specs, real logic, no mocks)
- Use `build_stubbed` attempts, so no database is needed.
- Percentage: 5 of 5 gives `100.0`, 0 of 5 gives `0.0`, 5 of 7 gives `71.4`, zero total gives `0.0`, an unfinished attempt gives `nil`.
- Message per band, one example each: 5 of 5, 5 of 7 and 2 of 7. (Corrected: the original said 3 of 7, which is 42.9% and belongs to the lowest band.)
- Exact boundaries: 1 of 2 (50%) is the middle band, 4 of 5 (80%) is the top band, 49 of 100 is the lowest, 79 of 100 is the middle, 80 of 100 is the top.
- Rounding trap: 1999 of 2500 is the middle band even though it displays as `80.0`.
- Zero total returns the lowest message and does not raise.
- Unfinished attempt returns `nil` for both methods.
- Repeat similar cases with a plain `each` loop over a list of inputs and expected results, not with a helper method.

## Out of scope
- Any HTTP endpoint, serializer or e-mail text (specs 07, 08 and 09)
- Translations and custom messages per quiz

## Done when
- Both methods behave as the tables above describe, including the boundaries and the rounding trap.
- `bundle exec rspec` is green for this spec, then move to spec 07.
