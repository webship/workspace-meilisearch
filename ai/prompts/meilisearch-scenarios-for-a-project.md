Write webship-js scenarios for a Meilisearch search engine of the workspace: its indexes, its searches and its keys.

The launch command below is for Claude Code, the default; the text between the triple quotes can be given to another AI CLI as it is.

```
claude --permission-mode bypassPermissions """
Write webship-js scenarios for the Meilisearch search engine <name> in this sites folder
# ~/workspace/<dev|test|sandboxes|demos> · container-based (DDEV by default) · nothing on the host
# the book Automated Functional Testing Recipes first (its README.md, then the matching chapter), from .claude/automated-functional-testing-recipes/ in the project, ~/.claude/automated-functional-testing-recipes/ or https://github.com/webship/webship-js-ai-agent/tree/2.0.x/automated-functional-testing-recipes

1. bash cmd-tools-testing.sh <name>   (when it has no cucumber.js yet)
2. Read the skill meilisearch-scenarios for the phrases, and the project's documents
3. Write tests/features/<subject>.feature: what a search should find, and what a key may not do; delete what you make
4. bash cmd-tools-testing.sh <name> --run --path tests/features/<subject>.feature, until it passes twice

Report the scenarios, what they check, and what passed.
"""
```
