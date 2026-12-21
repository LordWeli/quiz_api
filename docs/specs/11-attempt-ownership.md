# Spec 11 - Attempt ownership

## Objective
A user can only see and submit their own attempts. Trying to reach the attempts of another user returns an error.

## Contract
These endpoints now require `user_id`, the user who is asking. It goes in the query string of a `GET`, and in the body of the submit.

| Endpoint | Allowed when |
| --- | --- |
| `GET /attempts/:id?user_id=1` | the attempt belongs to user 1 |
| `POST /attempts/:id/submit` with `{ "user_id": 1, "answers": [...] }` | the attempt belongs to user 1 |
| `GET /users/:id/attempts?user_id=1` | `:id` is 1 |
| `GET /users/:id/stats?user_id=1` | `:id` is 1 |

The successful responses do not change.

## Rules
- The check happens in the query, so the data of another user is never loaded.
- A refused submit changes nothing: the attempt stays open and no job is enqueued.

## Errors
Same format as the previous specs.

- **400** `bad_request`: `user_id` is missing.
- **404** `not_found`: the attempt or the user is not of the user who is asking. The response is the same as for an id that does not exist, so it does not reveal which ids exist.

## Known limit
This is not authentication. The API trusts the `user_id` it receives, so a client can still send the id of another user on purpose. Real protection needs a credential, such as a token per user.
