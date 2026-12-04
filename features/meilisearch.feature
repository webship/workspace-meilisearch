Feature: The Meilisearch plugin on the dashboard
  Once the plugin is activated and installed, the sites folders offer the Meilisearch builder, each AI folder
  lists the items of its kind the plugin ships, and the Plugins page lists the plugin with what it ships.

  # Settings lists every plugin that was added; the package and what the plugin ships are on its own page.
  Scenario: Settings lists the plugin, and its own page names its package and what it ships
    Given I am on "/settings"
     Then I should see "Meilisearch"
     When I go to "/settings/plugin/meilisearch"
     Then I should see "@webship.co/workspace-meilisearch"
      And I should see "cmd-meilisearch-project.sh"
      And I should see "meilisearch-builder"

  Scenario: A sites folder offers the Meilisearch builder
    Given I am on "/dev"
     Then "option[value='cmd-meilisearch-project.sh']" should be attached

  # The AI folders are searched by name: with every plugin on, a folder lists more than one page of items.
  Scenario: The AI Agents folder lists the agents the plugin ships
    Given I am on "/ai-agents?q=meilisearch-"
     Then I should see "meilisearch-builder"
      And I should see "meilisearch-tester"

  Scenario: The AI Skills folder lists the skill the plugin ships
    Given I am on "/ai-skills?q=meilisearch-scenarios"
     Then I should see "meilisearch-scenarios"

  Scenario: The AI Commands folder lists the command the plugin ships
    Given I am on "/ai-commands?q=meilisearch-test"
     Then I should see "meilisearch-test"

  Scenario: The AI Prompts folder lists the prompts the plugin ships
    Given I am on "/ai-prompts?q=meilisearch-"
     Then I should see "meilisearch-build-and-test"
      And I should see "meilisearch-scenarios-for-a-project"
