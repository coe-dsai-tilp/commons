# Render docs/*.md to standalone HTML for local preview.
# Images (docs/img/) are embedded and shrunk to fit the page width.

DOCS_SRC  := $(wildcard docs/*.md)
DOCS_OUT  := build/docs
DOCS_HTML := $(patsubst docs/%.md,$(DOCS_OUT)/%.html,$(DOCS_SRC))

.PHONY: docs docs-md-preview clean

docs: docs-md-preview

docs-md-preview: $(DOCS_HTML)
	@echo "Preview: $(DOCS_OUT)/"

$(DOCS_OUT)/%.html: docs/%.md docs/preview.css
	@mkdir -p $(@D)
	pandoc --from gfm --to html5 --standalone --embed-resources \
	  --resource-path=docs --css=docs/preview.css \
	  --metadata title="$*" $< -o $@

clean:
	rm -rf build
