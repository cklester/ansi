-- Colours and styles for text in the terminal. See README.md.
namespace ansi

include std/dll.e
include std/error.e
include std/machine.e
include std/os.e
include std/search.e
include std/sequence.e
include std/unicode.e

constant
	COLOURS = {"black", "red", "green", "yellow", "blue", "magenta", "cyan", "white"},
	STYLES = { -- the name, the code that starts it, and the one that ends it
		{"bold", 1, 22}, {"dim", 2, 22}, {"italic", 3, 23}, {"underline", 4, 24},
		{"inverse", 7, 27}, {"strike", 9, 29}
	},
	ESC = 27

integer
	on = -1,        -- -1: not found out yet
	all_colours = 0 -- 1 if the terminal has 16 million colours, and not only 256

function setting(sequence name)
	object value = getenv(name)
	if atom(value) then
		return ""
	end if
	return value
end function

-- Is the standard output a terminal that knows these codes? On Windows, this also
-- tells the console to use them.
function is_terminal()
	ifdef WINDOWS then
		atom kernel = open_dll("kernel32.dll"),
			get_handle = define_c_func(kernel, "GetStdHandle", {C_INT}, C_POINTER),
			get_mode = define_c_func(kernel, "GetConsoleMode", {C_POINTER, C_POINTER}, C_INT),
			set_mode = define_c_func(kernel, "SetConsoleMode", {C_POINTER, C_UINT}, C_INT),
			handle = c_func(get_handle, {-11}), -- STD_OUTPUT_HANDLE
			place = allocate(4)
		integer good = c_func(get_mode, {handle, place})
		if good then
			-- ENABLE_VIRTUAL_TERMINAL_PROCESSING
			good = c_func(set_mode, {handle, or_bits(peek4u(place), 4)})
		end if
		free(place)
		return good != 0
	elsedef
		if find(setting("TERM"), {"", "dumb"}) then
			return 0
		end if
		atom libc = open_dll({"", "libc.dylib", "libc.so.6"})
		integer isatty = define_c_func(libc, "isatty", {C_INT}, C_INT)
		return isatty != -1 and c_func(isatty, {1}) != 0
	end ifdef
end function

procedure find_out()
	integer terminal = is_terminal()
	sequence force = setting("FORCE_COLOR")
	if length(setting("NO_COLOR")) then
		on = 0
	elsif length(force) then
		on = not equal(force, "0")
	else
		on = terminal
	end if
	ifdef WINDOWS then
		all_colours = 1
	elsedef
		all_colours = find(setting("COLORTERM"), {"truecolor", "24bit"}) != 0
	end ifdef
end procedure

-- 1 if text gets colours. That is so if the output is a terminal, and not a file or
-- another program. The user can set NO_COLOR=1 or FORCE_COLOR=1 to say otherwise.
public function enabled()
	if on = -1 then
		find_out()
	end if
	return on
end function

-- Turns colours on or off, whatever the output is
public procedure enable(integer yes)
	if on = -1 then
		find_out()
	end if
	on = yes != 0
end procedure

function hex_colour(sequence word)
	if length(word) != 7 then
		return -1
	end if
	sequence rgb = {0, 0, 0}
	for i = 2 to 7 do
		integer digit = find(word[i], "0123456789abcdef")
		if digit = 0 then
			digit = find(word[i], "0123456789ABCDEF")
		end if
		if digit = 0 then
			return -1
		end if
		integer part = floor(i / 2)
		rgb[part] = rgb[part] * 16 + digit - 1
	end for
	return rgb
end function

-- The nearest of the 6 levels that the 256 colours have: 0, 95, 135, 175, 215, 255
function level(integer x)
	if x < 48 then
		return 0
	elsif x < 115 then
		return 1
	end if
	return floor((x - 35) / 40)
end function

-- The codes for a style in words: {{start, end}, ...}
function codes(sequence words)
	sequence result = {}
	integer back = 0, bright = 0
	for word in split(words, ' ', 1) do
		integer colour = find(word, COLOURS), done = 1
		if equal(word, "on") and not back and not bright then
			back = 10
			done = 0
		elsif equal(word, "bright") and not bright then
			bright = 60
			done = 0
		elsif find(word, {"gray", "grey"}) and not bright then
			result = append(result, {sprintf("%d", 90 + back), sprintf("%d", 39 + back)})
		elsif colour then
			result = append(result, {sprintf("%d", 29 + colour + back + bright), sprintf("%d", 39 + back)})
		elsif word[1] = '#' and not bright then
			object rgb = hex_colour(word)
			if atom(rgb) then
				crash("ansi: %s is not a colour such as #ff8800", {word})
			end if
			sequence start
			if all_colours then
				start = sprintf("%d;2;%d;%d;%d", (38 + back) & rgb)
			else
				start = sprintf("%d;5;%d", {38 + back,
					16 + 36 * level(rgb[1]) + 6 * level(rgb[2]) + level(rgb[3])})
			end if
			result = append(result, {start, sprintf("%d", 39 + back)})
		else
			integer found = 0
			if not back and not bright then
				for s in STYLES do
					if equal(s[1], word) then
						result = append(result, {sprintf("%d", s[2]), sprintf("%d", s[3])})
						found = 1
					end if
				end for
			end if
			if not found then
				crash("ansi: \"%s\" does not fit in the style \"%s\"", {word, words})
			end if
		end if
		if done then
			back = 0
			bright = 0
		end if
	end for
	if back or bright then
		crash("ansi: a colour is missing at the end of the style \"%s\"", {words})
	end if
	return result
end function

function code(sequence s)
	return ESC & "[" & s & "m"
end function

-- The text in a style: words such as "bold", "red", "bright blue", "on yellow",
-- "#ff8800" or "on #202020", with spaces between them. Styled text can be part of other
-- styled text. If colours are off, the text stays as it is.
public function style(sequence text, sequence words)
	integer yes = enabled()
	sequence list = codes(words) -- also if they are off: a wrong word is always an error
	if not yes or length(text) = 0 then
		return text
	end if
	sequence before = "", after = ""
	for c in list do
		sequence start = code(c[1]), stop = code(c[2])
		-- where a style inside this one ends, this one goes on
		text = match_replace(stop, text, stop & start)
		before &= start
		after = stop & after
	end for
	return before & text & after
end function

public function red(sequence text)
	return style(text, "red")
end function

public function green(sequence text)
	return style(text, "green")
end function

public function yellow(sequence text)
	return style(text, "yellow")
end function

public function blue(sequence text)
	return style(text, "blue")
end function

public function magenta(sequence text)
	return style(text, "magenta")
end function

public function cyan(sequence text)
	return style(text, "cyan")
end function

public function gray(sequence text)
	return style(text, "gray")
end function

public function bold(sequence text)
	return style(text, "bold")
end function

public function dim(sequence text)
	return style(text, "dim")
end function

public function italic(sequence text)
	return style(text, "italic")
end function

public function underline(sequence text)
	return style(text, "underline")
end function

-- The text without colours, styles and other codes that start with ESC [
public function strip(sequence text)
	integer p = find(ESC, text)
	if p = 0 then
		return text
	end if
	sequence result = ""
	integer from = 1, n = length(text)
	while p do
		integer next = p + 1
		if p < n and text[p+1] = '[' then
			next = p + 2
			while next <= n and text[next] >= #20 and text[next] <= #3F do
				next += 1
			end while
			if next <= n and text[next] >= #40 and text[next] <= #7E then
				result &= text[from..p-1]
				from = next + 1
				next = from
			end if
		end if
		if next > n then
			exit
		end if
		p = find(ESC, text, next)
	end while
	return result & text[from..n]
end function

-- First and last of the characters that take two columns, mostly Chinese, Japanese,
-- Korean and emoji
constant WIDE = {
	{#1100, #115F}, {#2E80, #303E}, {#3041, #A4CF}, {#A960, #A97F}, {#AC00, #D7A3},
	{#F900, #FAFF}, {#FE30, #FE6F}, {#FF00, #FF60}, {#FFE0, #FFE6}, {#1F300, #1F64F},
	{#1F680, #1F6FF}, {#1F900, #1F9FF}, {#1FA70, #1FAFF}, {#20000, #3FFFD}
}

-- How many columns a line of text takes in the terminal, without its codes. Terminals
-- do not all agree about emoji.
public function width(sequence text)
	integer columns = 0
	for character in characters(strip(text)) do
		integer first = character[1]
		columns += 1
		if first >= #1100 then
			for w in WIDE do
				if first >= w[1] and first <= w[2] then
					columns += 1
					exit
				end if
			end for
		end if
	end for
	return columns
end function

-- Adds spaces up to a number of columns. side is where the text goes: 'l', 'r' or 'c'
public function pad(sequence text, integer columns, integer side = 'l')
	if not find(side, "lrc") then
		crash("ansi: pad() needs 'l', 'r' or 'c'")
	end if
	integer more = columns - width(text)
	if more <= 0 then
		return text
	elsif side = 'l' then
		return text & repeat(' ', more)
	elsif side = 'r' then
		return repeat(' ', more) & text
	end if
	integer left = floor(more / 2)
	return repeat(' ', left) & text & repeat(' ', more - left)
end function
