(function () {
    'use strict';

    window.formatUniYouthCsvCell = (text) => {
        const needsLiteralPrefix = /^[\t\r\n]|^[\s\uFEFF]*[=+\-@\uFF1D\uFF0B\uFF0D\uFF20]/u.test(text);
        const literal = needsLiteralPrefix ? "'" + text : text;
        return '"' + literal.replace(/"/g, '""') + '"';
    };
})();
