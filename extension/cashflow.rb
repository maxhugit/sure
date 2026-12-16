# The upstream image ships precompiled Propshaft assets. Patch sources and
# publish new URLs together, leaving old URLs valid for already open pages.
require "digest"
require "json"
def replace_once(text, old, replacement)
  abort "Incompatible Sure cash flow hook: #{old}" unless text.split(old, -1).size == 2
  text.sub!(old) { replacement }
end

assets = "public/assets"
manifest_path = "#{assets}/.manifest.json"
manifest = JSON.parse(File.read(manifest_path))
def patch_asset(assets, manifest, logical)
  path = "app/javascript/#{logical}"
  source = File.read(path)
  original = manifest.fetch(logical)
  abort "Unexpected compiled #{logical}" unless File.read("#{assets}/#{original}") == source
  yield source
  file = logical.sub(/(\.m?js)\z/, "-#{Digest::SHA256.hexdigest(source)[0,12]}\\1")
  File.write(path, source)
  File.write("#{assets}/#{file}", source)
  manifest[logical] = file
end

patch_asset(assets, manifest, "utils/sankey_subcategories.mjs") do |js|
  replace_once(js, '!String(nodes[index].id).includes("_sub_")',
    '!(String(nodes[index].id).includes("_sub_") || String(nodes[index].id).startsWith("expense_invested_"))')
end

patch_asset(assets, manifest, "controllers/sankey_chart_controller.js") do |js|
  replace_once(js, 'this.connected = true;', <<~'JS')
    this.connected = true;
    this.modeListener = () => {
      this.zoomRootId = null;
      this.#syncZoomControls();
      this.#draw();
    };
    this.widget = this.element.closest("#cashflow-sankey-chart") || this.element;
    const section = this.widget.closest('[data-section-key="cashflow_sankey"]');
    const template = section?.querySelector("[data-flow-mode]");
    const dialog = this.element.closest("dialog");
    this.modeButton = template;
    if (dialog && template) {
      // The modal traps focus, so give it a separate control beside Close.
      const close = dialog.querySelector("header button");
      this.modeButton = template.cloneNode(true);
      this.modeButton.classList.add("ml-auto");
      if (close) {
        close.style.marginLeft = "0";
        close.before(this.modeButton);
      }
    }
    this.onModeClick = () => this.toggleSimple();
    this.modeButton?.addEventListener("click", this.onModeClick);
    this.widget.addEventListener("cashflow:mode", this.modeListener);
  JS
  replace_once(js, "this.connected = false;", <<~'JS')
    this.connected = false;
    this.modeButton?.removeEventListener("click", this.onModeClick);
    if (this.modeButton?.closest("dialog")) this.modeButton.remove();
    this.widget.removeEventListener("cashflow:mode", this.modeListener);
  JS
  replace_once(js, "  zoomOut() {", <<~'JS')
    toggleSimple() {
      this.widget.dataset.simpleFlows = String(this.widget.dataset.simpleFlows !== "true");
      this.widget.dispatchEvent(new Event("cashflow:mode"));
    }

    #simple(width) {
      return width < this.constructor.SUBCATEGORY_MIN_WIDTH ||
        this.widget.dataset.simpleFlows === "true";
    }

    #syncMode(width) {
      const button = this.modeButton;
      if (!button) return;
      button.hidden = !!this.zoomRootId || width < this.constructor.SUBCATEGORY_MIN_WIDTH;
      const simple = this.#simple(width);
      button.title = simple ? button.dataset.detailed : button.dataset.simple;
      button.setAttribute("aria-label", button.title);
      button.querySelector("[data-simplify]").hidden = simple;
      button.querySelector("[data-detail]").hidden = !simple;
    }

    zoomOut() {
  JS
  replace_once(js, 'const width = this.#chartWidth();', "const width = this.#chartWidth();\n    this.#syncMode(width);")
  replace_once(js, 'if (!this.#chartElement().querySelector("svg"))', "this.#syncMode(this.#chartWidth());\n    if (!this.#chartElement().querySelector(\"svg\"))")
  replace_once(js, 'return width < this.constructor.SUBCATEGORY_MIN_WIDTH'+"\n      ?", 'return this.#simple(width)'+"\n      ?")
end
File.write(manifest_path, JSON.generate(manifest))
path = "app/views/pages/dashboard.html.erb"
view = File.read(path)
anchor = '<% if section[:key] == "cashflow_sankey" && section[:locals][:sankey_data][:links].present? %>'
replace_once(view, anchor, anchor + "\n" + <<~'ERB')
  <% fr = I18n.locale.to_s.start_with?("fr") %>
  <button type="button" data-flow-mode hidden
    class="flex items-center justify-center w-6 h-6 rounded-md text-secondary hover:text-primary hover:bg-container-inset-hover transition-colors"
    data-simple="<%= fr ? 'Vue simplifiée' : 'Simplify' %>"
    data-detailed="<%= fr ? 'Vue détaillée' : 'Show details' %>">
    <span data-simplify aria-hidden="true">
      <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round">
        <path d="M4 5h16M4 12h16M4 19h16"/>
      </svg>
    </span>
    <span data-detail aria-hidden="true" hidden>
      <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
        <path d="M3 4h12M6 9v10h5M6 12h5M15 12h6M15 19h6"/>
      </svg>
    </span>
  </button>
ERB
File.write(path, view)
