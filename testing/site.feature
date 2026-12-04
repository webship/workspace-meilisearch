# A first feature for a Meilisearch project of the workspace, written by its plugin's testing setup: made-up books
# indexed (tests/data/books.json), found with a typo and a filter, a key that may only search, and no key refused. The
# step pack (@webship-js/meilisearch-steps) has more: sorts, facets, synonyms, the dashboard (in development mode).
Feature: The project's search engine
  Documents are indexed and found; every request needs a key, and a limited key is refused outside its rights.

  Background:
    Given the search engine has the index "webship-first-feature" with the documents of "tests/data/books.json"

  Scenario: Found with a typo and a filter
    Given the search engine's index "webship-first-feature" has the filterable attributes "genre"
    When I search the search engine's index "webship-first-feature" for "lighthous" filtered by "genre = mystery"
    Then the search engine should find "The Winter Lighthouse" in its "title"

  Scenario: Keys
    When I send the search engine "GET /indexes" without a key
    Then the search engine should answer 401 "missing_authorization_header"
    Given the search engine has a key "reader" that may only "search" on "webship-first-feature"
    When I send the search engine "DELETE /indexes/webship-first-feature" with the key "reader"
    Then the search engine should answer 403 "invalid_api_key"
    And the search engine should be available
