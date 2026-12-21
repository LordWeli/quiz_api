# README

This README would normally document whatever steps are necessary to get the
application up and running.

Things you may want to cover:

* Ruby version

* System dependencies

* Configuration

* Database creation

* Database initialization

* How to run the test suite

* Services (job queues, cache servers, search engines, etc.)

  Background jobs use Solid Queue, stored in the primary database. In
  development, run the worker in a second terminal next to `bin/dev`:

  ```bash
  bin/jobs
  ```

  Without it, jobs are enqueued but never run.

* Deployment instructions

* ...
