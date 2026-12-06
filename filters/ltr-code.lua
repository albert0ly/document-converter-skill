-- Keep code blocks left-to-right inside right-to-left documents.
function CodeBlock(el)
  return pandoc.Div({ el }, pandoc.Attr("", {}, { dir = "ltr" }))
end
