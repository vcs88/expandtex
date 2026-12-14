-- expandtex-html-dom.lua
-- ExpandTeX 0.5.1 -- HTML element tree, serialization, interface texts and simple JSON.
local D = {}

----------------------------------------------------------------------
-- Tree: element {tag=, a={attributes}, c={children}}, text {text=}, raw html {raw=}
----------------------------------------------------------------------
function D.E(tag, attrs, ...)
  local el = { tag = tag, a = attrs or {}, c = {} }
  for _, ch in ipairs({ ... }) do el.c[#el.c + 1] = ch end
  return el
end
function D.T(s) return { text = s } end
function D.RAW(s) return { raw = s } end
function D.append(el, ch) el.c[#el.c + 1] = ch; ch.parent = el; return ch end

local VOID = { br = true, img = true, hr = true, meta = true, input = true, link = true, col = true }

local function esc(s)
  return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end
local function esca(s)
  return (s:gsub("&", "&amp;"):gsub('"', "&quot;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end
D.esc, D.esca = esc, esca

local function attrs_to_string(a)
  local keys = {}
  for k in pairs(a) do keys[#keys + 1] = k end
  table.sort(keys, function(x, y)
    -- class and id first, then alphabetical order
    local px = (x == "id" and 1) or (x == "class" and 2) or 3
    local py = (y == "id" and 1) or (y == "class" and 2) or 3
    if px ~= py then return px < py end
    return x < y
  end)
  local out = {}
  for _, k in ipairs(keys) do
    local v = a[k]
    if v == true then out[#out + 1] = k
    elseif v ~= false and v ~= nil then out[#out + 1] = k .. '="' .. esca(tostring(v)) .. '"' end
  end
  return #out > 0 and (" " .. table.concat(out, " ")) or ""
end

function D.serialize(node, out)
  out = out or {}
  if node.text then
    out[#out + 1] = esc(node.text)
  elseif node.raw then
    out[#out + 1] = node.raw
  else
    local tag = node.tag
    if tag == "" or tag == nil then
      for _, ch in ipairs(node.c) do D.serialize(ch, out) end
    else
      out[#out + 1] = "<" .. tag .. attrs_to_string(node.a) .. ">"
      if not VOID[tag] then
        for _, ch in ipairs(node.c) do D.serialize(ch, out) end
        out[#out + 1] = "</" .. tag .. ">"
      end
    end
  end
  return out
end
function D.to_html(node) return table.concat(D.serialize(node)) end

-- walks the tree in document order: fn(node, parent, index)
function D.walk(node, fn)
  local function rec(n)
    if fn(n) == false then return end
    if n.c then
      local i = 1
      while i <= #n.c do
        local ch = n.c[i]
        ch.parent = n
        rec(ch)
        i = i + 1
      end
    end
  end
  rec(node)
end

----------------------------------------------------------------------
-- minimal JSON
----------------------------------------------------------------------
local function jstr(s)
  s = s:gsub('[%c"\\]', function(c)
    if c == '"' then return '\\"' elseif c == "\\" then return "\\\\"
    elseif c == "\n" then return "\\n" elseif c == "\r" then return "\\r" elseif c == "\t" then return "\\t"
    else return string.format("\\u%04x", c:byte()) end
  end)
  s = s:gsub("</", "<\\/")      -- safe inside <script>
  return '"' .. s .. '"'
end
function D.json(v)
  local t = type(v)
  if t == "string" then return jstr(v)
  elseif t == "number" then
    if v == math.floor(v) then return string.format("%d", v) end
    return string.format("%.6g", v)
  elseif t == "boolean" then return v and "true" or "false"
  elseif t == "table" then
    if #v > 0 or next(v) == nil then
      local parts = {}
      for i, x in ipairs(v) do parts[i] = D.json(x) end
      return "[" .. table.concat(parts, ",") .. "]"
    end
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = tostring(k) end
    table.sort(keys)
    local parts = {}
    for _, k in ipairs(keys) do
      local val = v[k]
      if val == nil then val = v[tonumber(k)] end
      parts[#parts + 1] = jstr(k) .. ":" .. D.json(val)
    end
    return "{" .. table.concat(parts, ",") .. "}"
  end
  return "null"
end

----------------------------------------------------------------------
-- Interface texts and names (en, es, fr, de, it)
----------------------------------------------------------------------
D.UI = {
  en = {
    abstract = "Abstract", contents = "Contents", references = "References", figure = "Figure",
    table = "Table", proof = "Proof", notes = "Notes", page = "Page", pages = "Pages",
    expand_all = "Expand all", collapse_all = "Collapse all", reset = "Reset", hint_close = "click to collapse", hint_open = "click to expand",
    goto_page = "Go to page", go = "Go", search = "Search", search_ph = "Search the text",
    results = "results", result = "result", no_results = "No results", back = "Back to where you were",
    skip = "Skip to content", toc = "Table of contents", toggle_toc = "Contents",
    current_page = "Page", of = "of", closed_note = "closed", close = "Close",
    section = "Section", chapter = "Chapter", equation = "Equation", appendix = "Appendix",
    part = "Part", expanded_pdf = "Page numbers follow the expanded PDF",
    opened = "Opened", all_open = "All sections expanded", all_closed = "All sections collapsed",
    ref_unknown = "?", figure_alt = "Figure", see = "see", footnote = "Footnote",
    months = { "January", "February", "March", "April", "May", "June", "July", "August", "September",
               "October", "November", "December" },
    date = function(d, m, y, M) return M .. " " .. d .. ", " .. y end,
  },
  es = {
    abstract = "Resumen", contents = "Índice", references = "Referencias", figure = "Figura",
    table = "Tabla", proof = "Demostración", notes = "Notas", page = "Página", pages = "Páginas",
    expand_all = "Expandir todo", collapse_all = "Contraer todo", reset = "Restablecer", hint_close = "clic para contraer", hint_open = "clic para expandir",
    goto_page = "Ir a la página", go = "Ir", search = "Buscar", search_ph = "Buscar en el texto",
    results = "resultados", result = "resultado", no_results = "Sin resultados",
    back = "Volver a donde estabas", skip = "Saltar al contenido", toc = "Índice",
    toggle_toc = "Índice", current_page = "Página", of = "de", closed_note = "cerradas",
    close = "Cerrar", section = "Sección", chapter = "Capítulo", equation = "Ecuación",
    appendix = "Apéndice", part = "Parte", expanded_pdf = "La numeración sigue el PDF expandido",
    opened = "Abierto", all_open = "Todas las secciones expandidas", all_closed = "Todas las secciones contraídas",
    ref_unknown = "?", figure_alt = "Figura", see = "ver", footnote = "Nota al pie",
    months = { "enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto",
               "septiembre", "octubre", "noviembre", "diciembre" },
    date = function(d, m, y, M) return d .. " de " .. M .. " de " .. y end,
  },
  fr = {
    abstract = "Résumé", contents = "Table des matières", references = "Références", figure = "Figure",
    table = "Tableau", proof = "Démonstration", notes = "Notes", page = "Page", pages = "Pages",
    expand_all = "Tout développer", collapse_all = "Tout replier", reset = "Réinitialiser", hint_close = "cliquer pour replier", hint_open = "cliquer pour développer",
    goto_page = "Aller à la page", go = "Aller", search = "Rechercher", search_ph = "Rechercher dans le texte",
    results = "résultats", result = "résultat", no_results = "Aucun résultat",
    back = "Revenir où vous étiez", skip = "Aller au contenu", toc = "Table des matières",
    toggle_toc = "Sommaire", current_page = "Page", of = "sur", closed_note = "fermées",
    close = "Fermer", section = "Section", chapter = "Chapitre", equation = "Équation",
    appendix = "Annexe", part = "Partie", expanded_pdf = "La numérotation suit le PDF développé",
    opened = "Ouvert", all_open = "Toutes les sections développées", all_closed = "Toutes les sections repliées",
    ref_unknown = "?", figure_alt = "Figure", see = "voir", footnote = "Note de bas de page",
    months = { "janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août",
               "septembre", "octobre", "novembre", "décembre" },
    date = function(d, m, y, M) return d .. " " .. M .. " " .. y end,
  },
  de = {
    abstract = "Zusammenfassung", contents = "Inhaltsverzeichnis", references = "Literatur", figure = "Abbildung",
    table = "Tabelle", proof = "Beweis", notes = "Anmerkungen", page = "Seite", pages = "Seiten",
    expand_all = "Alles aufklappen", collapse_all = "Alles zuklappen", reset = "Zurücksetzen", hint_close = "zum Zuklappen klicken", hint_open = "zum Aufklappen klicken",
    goto_page = "Gehe zu Seite", go = "Los", search = "Suchen", search_ph = "Im Text suchen",
    results = "Treffer", result = "Treffer", no_results = "Keine Treffer",
    back = "Zurück zur vorherigen Stelle", skip = "Zum Inhalt springen", toc = "Inhaltsverzeichnis",
    toggle_toc = "Inhalt", current_page = "Seite", of = "von", closed_note = "geschlossen",
    close = "Schließen", section = "Abschnitt", chapter = "Kapitel", equation = "Gleichung",
    appendix = "Anhang", part = "Teil", expanded_pdf = "Die Nummerierung folgt dem erweiterten PDF",
    opened = "Geöffnet", all_open = "Alle Abschnitte aufgeklappt", all_closed = "Alle Abschnitte zugeklappt",
    ref_unknown = "?", figure_alt = "Abbildung", see = "siehe", footnote = "Fußnote",
    months = { "Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September",
               "Oktober", "November", "Dezember" },
    date = function(d, m, y, M) return d .. ". " .. M .. " " .. y end,
  },
  it = {
    abstract = "Sommario", contents = "Indice", references = "Riferimenti", figure = "Figura",
    table = "Tabella", proof = "Dimostrazione", notes = "Note", page = "Pagina", pages = "Pagine",
    expand_all = "Espandi tutto", collapse_all = "Comprimi tutto", reset = "Ripristina", hint_close = "clicca per comprimere", hint_open = "clicca per espandere",
    goto_page = "Vai alla pagina", go = "Vai", search = "Cerca", search_ph = "Cerca nel testo",
    results = "risultati", result = "risultato", no_results = "Nessun risultato",
    back = "Torna dove eri", skip = "Vai al contenuto", toc = "Indice",
    toggle_toc = "Indice", current_page = "Pagina", of = "di", closed_note = "chiuse",
    close = "Chiudi", section = "Sezione", chapter = "Capitolo", equation = "Equazione",
    appendix = "Appendice", part = "Parte", expanded_pdf = "La numerazione segue il PDF esteso",
    opened = "Aperto", all_open = "Tutte le sezioni espanse", all_closed = "Tutte le sezioni compresse",
    ref_unknown = "?", figure_alt = "Figura", see = "vedi", footnote = "Nota a piè di pagina",
    months = { "gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio", "agosto",
               "settembre", "ottobre", "novembre", "dicembre" },
    date = function(d, m, y, M) return d .. " " .. M .. " " .. y end,
  },
  pt = {
    abstract = "Resumo", contents = "Sumário", references = "Referências", figure = "Figura",
    table = "Tabela", proof = "Demonstração", notes = "Notas", page = "Página", pages = "Páginas",
    expand_all = "Expandir tudo", collapse_all = "Recolher tudo", reset = "Restaurar", hint_close = "clique para recolher", hint_open = "clique para expandir",
    goto_page = "Ir para a página", go = "Ir", search = "Buscar", search_ph = "Buscar no texto",
    results = "resultados", result = "resultado", no_results = "Nenhum resultado",
    back = "Voltar ao ponto anterior", skip = "Ir para o conteúdo", toc = "Sumário",
    toggle_toc = "Sumário", current_page = "Página", of = "de", closed_note = "fechadas",
    close = "Fechar", section = "Seção", chapter = "Capítulo", equation = "Equação",
    appendix = "Apêndice", part = "Parte", expanded_pdf = "A numeração segue o PDF expandido",
    opened = "Aberto", all_open = "Todas as seções expandidas", all_closed = "Todas as seções recolhidas",
    ref_unknown = "?", figure_alt = "Figura", see = "ver", footnote = "Nota de rodapé",
    months = { "janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho", "agosto",
               "setembro", "outubro", "novembro", "dezembro" },
    date = function(d, m, y, M) return d .. " de " .. M .. " de " .. y end,
  },
}

function D.ui(lang) return D.UI[lang] or D.UI.en end

function D.today(lang)
  local ui = D.ui(lang)
  local t = os.date("*t")
  return ui.date(t.day, t.month, t.year, ui.months[t.month])
end

return D
