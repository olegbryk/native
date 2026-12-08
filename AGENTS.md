# Ruby and RSpec conventions

These instructions cover Ruby code and specs only. Follow the existing Rails
architecture and the repository's RuboCop configuration; keep unrelated files
and behavior untouched.

## Ruby

- Use two-space indentation and the formatting enforced by RuboCop.
- Add `# frozen_string_literal: true` to new Ruby files. Do not change existing
  files only to add the comment.
- Prefer small methods with clear inputs, outputs, and failure behavior. Follow
  nearby patterns instead of introducing abstractions or dependencies for one
  use.
- Do not add speculative fallbacks. Investigate a real failure and its cause
  before adding a fallback path.
- Fix RuboCop offenses by refactoring. Disable a cop only when it blocks a
  necessary implementation and refactoring cannot resolve it; keep any
  exception limited to the specific line or case.
- Keep credentials and private user content out of source code and logs. Do not
  make real external API calls from specs.

## RSpec

- Put specs under `spec/` in `*_spec.rb` files. Do not add Minitest tests.
- Require `rails_helper` for Rails-dependent specs. Use `spec_helper` only for
  specs that do not need the Rails application.
- Describe the class or behavior under test; organize meaningful variations
  with `context` blocks. Keep each example focused on one behavior.
- Use `let` for lazy setup and a named `subject` when the main result is reused.
  Keep setup close to the examples that need it; avoid large shared fixtures.
- Express assertions with `expect(...).to` and RSpec matchers. Prefer request
  specs for HTTP behavior, model specs for persistence behavior, and lib specs
  for isolated Ruby logic.
- Keep examples concise. Split examples with many expectations or use
  `aggregate_failures`; reduce excessive `let` setup by moving data into helper
  methods or narrower contexts. Do not disable `RSpec/MultipleExpectations`,
  `RSpec/MultipleMemoizedHelpers`, or `RSpec/ExampleLength` just to preserve an
  overgrown example.
- Stub external services and nondeterministic inputs. Keep specs independent
  from live APIs, wall-clock timing, and execution order.
- Run a focused spec with `bundle exec rspec spec/path/to/file_spec.rb`; run the
  full suite with `bundle exec rspec` when verification is requested.
