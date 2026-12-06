.pragma library

// Arithmetic for the launcher's calculator row: + - * / ^ %, parentheses,
// unary minus. A hand-written parser rather than eval(): the launcher text
// box also runs shell commands, so nothing typed into it is ever executed as
// code. Kept free of QML so it can be tested with plain node.

// Characters an expression may contain. Anything else (letters, quotes,
// pipes) means the query is an app search or a shell command, not a sum.
var EXPRESSION_CHARACTERS = /^[0-9.,+\-*/x×÷^%()\s]+$/;
var OPERATOR = /[+\-*/x×÷^%]/;

// True when the query should be treated as a calculation at all, even if it
// is still incomplete ("12+"). The launcher uses this to switch modes so a
// half-typed sum never flips into "run as shell command".
function looksLikeExpression(text) {
    var trimmed = text.trim();
    return EXPRESSION_CHARACTERS.test(trimmed)
        && /[0-9]/.test(trimmed)
        && OPERATOR.test(trimmed.replace(/^[+-]/, ""));
}

// Returns { value, text } or null when the input does not parse (yet).
// A comma is read as the decimal separator (Spanish keyboard habit) and the
// result is written back with whichever separator the input used.
function evaluate(input) {
    if (!looksLikeExpression(input)) return null;

    var source = input.replace(/\s+/g, "").replace(/,/g, ".");
    var position = 0;

    function peek() { return source[position]; }

    function number() {
        var match = /^(\d+\.?\d*|\.\d+)/.exec(source.slice(position));
        if (!match) throw new Error("number expected");
        position += match[0].length;
        return parseFloat(match[0]);
    }

    function primary() {
        if (peek() === "(") {
            position++;
            var inner = expression();
            // A missing ")" at the very end is tolerated: you are still typing.
            if (peek() === ")") position++;
            else if (position < source.length) throw new Error(") expected");
            return inner;
        }
        return number();
    }

    function postfix() {
        var value = primary();
        while (peek() === "%") { position++; value /= 100; }
        return value;
    }

    // -2^2 is -4, and 2^3^2 is 2^9: exponent binds tighter than unary minus
    // and associates to the right.
    function power() {
        var base = postfix();
        if (peek() === "^") { position++; return Math.pow(base, unary()); }
        return base;
    }

    function unary() {
        if (peek() === "-") { position++; return -unary(); }
        if (peek() === "+") { position++; return unary(); }
        return power();
    }

    function term() {
        var value = unary();
        for (;;) {
            var operator = peek();
            if (operator === "*" || operator === "x" || operator === "×") { position++; value *= unary(); }
            else if (operator === "/" || operator === "÷") { position++; value /= unary(); }
            else return value;
        }
    }

    function expression() {
        var value = term();
        for (;;) {
            if (peek() === "+") { position++; value += term(); }
            else if (peek() === "-") { position++; value -= term(); }
            else return value;
        }
    }

    var value;
    try {
        value = expression();
    } catch (error) {
        return null;
    }
    if (position !== source.length || !isFinite(value)) return null;

    // 12 significant digits hides binary noise (0.1+0.2 → 0.3) without
    // rounding anything a person would type.
    var rounded = Number(value.toPrecision(12));
    var text = String(rounded);
    if (/e/.test(text)) text = rounded.toPrecision(6);
    if (input.indexOf(",") >= 0) text = text.replace(".", ",");
    return { value: rounded, text: text };
}
