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
  replace_once(js, '["chart", "zoomOutButton"]', '["chart", "zoomOutButton", "simpleButton"]')
  replace_once(js, 'this.connected = true;', <<~'JS')
    this.connected = true;
    this.modeListener = () => {
      this.zoomRootId = null;
      this.#syncZoomControls();
      this.#draw();
    };
    this.widget = this.element.closest("#cashflow-sankey-chart") || this.element;
    this.widget.addEventListener("cashflow:mode", this.modeListener);
  JS
  replace_once(js, "this.connected = false;", <<~'JS')
    this.connected = false;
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
      for (const button of this.simpleButtonTargets) {
        button.hidden = !!this.zoomRootId || width < this.constructor.SUBCATEGORY_MIN_WIDTH;
        button.setAttribute("aria-pressed", String(this.#simple(width)));
        button.querySelector("span").textContent = this.#simple(width)
          ? button.dataset.detailed : button.dataset.simple;
      }
    }

    zoomOut() {
  JS
  replace_once(js, 'const width = this.#chartWidth();', "const width = this.#chartWidth();\n    this.#syncMode(width);")
  replace_once(js, 'if (!this.#chartElement().querySelector("svg"))', "this.#syncMode(this.#chartWidth());\n    if (!this.#chartElement().querySelector(\"svg\"))")
  replace_once(js, 'return width < this.constructor.SUBCATEGORY_MIN_WIDTH'+"\n      ?", 'return this.#simple(width)'+"\n      ?")
end
File.write(manifest_path, JSON.generate(manifest))
path = "app/views/pages/dashboard/_cashflow_sankey_chart.html.erb"
view = File.read(path)
replace_once(view, '<div class="flex justify-start px-4">', <<~'ERB')
  <div class="flex items-center justify-start px-4 gap-2">
    <% fr = I18n.locale.to_s.start_with?("fr") %>
    <button type="button" class="text-xs font-medium text-secondary rounded-lg border border-primary px-3 py-1 hover:text-primary"
      data-sankey-chart-target="simpleButton" data-action="click->sankey-chart#toggleSimple"
      data-simple="<%= fr ? 'Vue simplifiée' : 'Simplify' %>"
      data-detailed="<%= fr ? 'Vue détaillée' : 'Show details' %>"
      aria-label="<%= fr ? 'Vue simplifiée' : 'Simplified view' %>" aria-pressed="false" hidden>
      <span></span>
    </button>
ERB
File.write(path, view)
