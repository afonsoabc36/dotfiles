local opt = vim.opt

-- Enable display of list characters
opt.list = true

-- Customize the characters used
opt.listchars = {
  space = '·', -- Small dot for ordinary spaces
  tab = '→ ', -- Arrow and space for tabs
  trail = '•', -- Bullet for trailing spaces
  nbsp = '␣', -- Non-breaking spaces
  eol = '↲', -- Optional: End-of-line character
}
