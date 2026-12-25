// Host of a DaoMaiUI WebAssembly app (daomaiui/run_wasm.tg). It blits the
// pixels the module rasterized and forwards input; no application logic.
//
//   duiWasm.start({ canvas, wasm: "app.wasm", font: "font.ttf", bold: "font-bold.ttf" })
//   faces: [iconUrl, displayUrl, monoUrl] loads the further fonts of box trees.
//     .then(function (app) { app.setFrame(streamId, width, height, rgbaBytes); });
//
// remote: {url, token}  for a run_wasm_remote module: the serve_app gateway.
// mcp: {port, token}    for a module built with dui_view_mcp_wasm(): connect to
//                       `daomaiui-view-mcp PORT TOKEN --wasm` on 127.0.0.1.
(function (root) {
  "use strict";

  // DUI_KEY_* (daomaiui/core/types_input.tg), by KeyboardEvent.key.
  var NAMED = { Tab: 1, Enter: 2, " ": 3, Escape: 4, Backspace: 5, Delete: 6, ArrowLeft: 7,
    ArrowRight: 8, ArrowUp: 9, ArrowDown: 10, Home: 11, End: 12, PageUp: 13, PageDown: 14 };
  var PUNCT = { Semicolon: 325, Equal: 326, Comma: 327, Minus: 328, Period: 329, Slash: 330,
    Backquote: 331, BracketLeft: 332, Backslash: 333, BracketRight: 334, Quote: 335 };
  // DUI_CURSOR_* (daomaiui/core/types_output.tg), in order.
  var CURSORS = ["default", "pointer", "text", "ew-resize", "ns-resize", "none", "nwse-resize",
    "nesw-resize", "grab", "grabbing", "not-allowed", "move", "copy", "help"];

  function keyCode(e) {
    if (NAMED[e.key]) return NAMED[e.key];
    var m = /^(?:Key([A-Z])|(?:Digit|Numpad)([0-9]))$/.exec(e.code);
    if (m) return (m[1] || m[2]).charCodeAt(0);
    var f = /^F([0-9]+)$/.exec(e.key);
    if (f) return 300 + +f[1];          // F1..F24 = 301..324
    return PUNCT[e.code] || 0;
  }

  function mods(e) {
    return (e.shiftKey ? 1 : 0) | (e.ctrlKey ? 2 : 0) | (e.altKey ? 4 : 0) | (e.metaKey ? 8 : 0);
  }

  function fetchBytes(url, optional) {
    return fetch(url).then(function (r) {
      if (r.ok) return r.arrayBuffer().then(function (b) { return new Uint8Array(b); });
      if (optional) return new Uint8Array(0);
      throw new Error(url + ": HTTP " + r.status);
    });
  }

  function start(options) {
    var canvas = options.canvas;
    var ctx = canvas.getContext("2d");
    var encoder = new TextEncoder();
    var decoder = new TextDecoder();
    var exports = null;
    var memory = null;
    var image = null;
    var raf = 0;
    var timer = 0;
    var dead = false;
    var scale = 1;

    // The hidden field that receives the keyboard, the IME and the clipboard.
    var field = document.createElement("textarea");
    field.id = "dui-input";
    field.setAttribute("autocapitalize", "off");
    field.setAttribute("autocomplete", "off");
    field.setAttribute("autocorrect", "off");
    field.spellcheck = false;
    field.setAttribute("aria-label", "text input");
    var HIDDEN = "position:fixed;left:0;top:0;width:1px;height:1px;opacity:0;padding:0;border:0;" +
      "resize:none;overflow:hidden;white-space:pre;pointer-events:none;";
    field.style.cssText = HIDDEN;
    field.inputMode = "none";
    document.body.appendChild(field);
    var ime = { wanted: false, x: 0, y: 0, w: 0, h: 0, composing: false };
    var socket = null;           // to the serve_app gateway
    var mcpReply = "";

    function fail(e) {
      dead = true;
      var message = "DaoMaiUI: " + (e && e.message ? e.message : e);
      console.error(message);
      if (options.onError) options.onError(message);
    }

    function view(ptr, len) { return new Uint8Array(memory.buffer, ptr >>> 0, len >>> 0); }
    function text(ptr, len) { return decoder.decode(view(ptr, len)); }

    // Hand bytes to the module in blocks of its own allocator.
    function withBlocks(parts, call) {
      var ptrs = parts.map(function (p) {
        var ptr = exports.tigr_alloc(p.length + 1);
        view(ptr, p.length).set(p);
        return ptr;
      });
      var result = call(ptrs);
      ptrs.forEach(function (ptr) { exports.tigr_free(ptr); });
      return result;
    }

    function enter(call) {
      if (dead) return undefined;
      try { return call(); } catch (e) { fail(e); return undefined; }
    }

    function schedule() {
      if (!raf && !dead) raf = requestAnimationFrame(frame);
    }

    function frame(now) {
      raf = 0;
      clearTimeout(timer);
      var next = enter(function () { return exports.dui_wasm_frame(now | 0); });
      if (next === 0) schedule();
      else if (next > 0) timer = setTimeout(schedule, next);
    }

    function input(call) {
      enter(call);
      schedule();
    }

    function sendText(value, isIme) {
      if (!value) return;
      var raw = encoder.encode(value);
      input(function () {
        withBlocks([raw], function (p) { exports.dui_wasm_text(p[0], raw.length, isIme ? 1 : 0); });
      });
    }

    function placeField() {
      var left = ime.x / scale, top = ime.y / scale, height = Math.max(16, ime.h / scale);
      if (ime.composing) {
        // The core draws no preedit, so the field itself shows the composition
        // (and the module hides the placeholder under it, see composing()).
        field.style.cssText = "position:fixed;margin:0;padding:0 2px;border:0;outline:0;border-bottom:1px solid #333;" +
          "resize:none;overflow:hidden;white-space:pre;background:#fff;color:#111;" +
          "font:14pt dui-font,system-ui,sans-serif;left:" + left + "px;top:" + top + "px;height:" + height +
          "px;width:" + Math.max(40, field.value.length * 12 + 16) + "px;";
      } else {
        field.style.cssText = HIDDEN + "left:" + left + "px;top:" + top + "px;";
      }
    }

    function composing(on) {
      ime.composing = on;
      input(function () { exports.dui_wasm_composing(on ? 1 : 0); });
    }

    // Hand one remote UI event to the module: 0 open, 1 message, 2 closed.
    function remoteEvent(kind, bytes) {
      input(function () {
        withBlocks([bytes], function (p) { exports.dui_wasm_remote(kind, p[0], bytes.length); });
      });
    }

    function remoteConnect(remote) {
      var ws;
      try {
        ws = new WebSocket(remote.url);
      } catch (e) {
        console.warn(e);
        remoteEvent(2, new Uint8Array(0));
        return;
      }
      ws.binaryType = "arraybuffer";
      socket = ws;
      ws.onopen = function () { remoteEvent(0, encoder.encode(remote.token || "")); };
      ws.onmessage = function (e) {
        if (typeof e.data !== "string") remoteEvent(1, new Uint8Array(e.data));
      };
      ws.onclose = function () { socket = null; remoteEvent(2, new Uint8Array(0)); };
    }

    function mcpConnect(mcp) {
      var port = Number(mcp.port);
      if (!(port > 0 && port < 65536) || !mcp.token) return;
      var ws = new WebSocket("ws://127.0.0.1:" + port + "/debug?token=" + encodeURIComponent(mcp.token));
      ws.onmessage = function (e) {
        var command = JSON.parse(e.data);
        var body = encoder.encode(JSON.stringify({ tool: command.tool, arguments: command.arguments || {} }));
        var started = performance.now();
        (function attempt() {
          if (dead || ws.readyState !== 1) return;
          mcpReply = "";
          enter(function () {
            withBlocks([body], function (p) {
              exports.dui_wasm_mcp(p[0], body.length, (performance.now() - started) | 0);
            });
          });
          if (mcpReply === "" && !dead) setTimeout(attempt, 30);     // view.wait_for
          else ws.send(mcpReply);
          schedule();
        })();
      };
      ws.onclose = function () { if (!dead) setTimeout(function () { mcpConnect(mcp); }, 1000); };
    }

    var SUSPEND = {};            // thrown by dui_suspend to leave _start
    var imports = {
      dui_suspend: function () { throw SUSPEND; },
      write: function (fd, ptr, len) { (fd === 2 ? console.error : console.log)(text(ptr, len)); },
      exit: function (code) { throw new Error("the program ended with status " + code); },
      dui_mcp_reply: function (ptr, len) { mcpReply = text(ptr, len); },
      dui_ws_send: function (ptr, len) {
        if (socket && socket.readyState === 1) socket.send(view(ptr, len).slice());
      },
      dui_ws_close: function () {
        if (socket) { socket.onclose = null; socket.close(); socket = null; }
      },
      dui_present: function (ptr, w, h) {
        if (!image || image.width !== w || image.height !== h) {
          canvas.width = w;
          canvas.height = h;
          image = ctx.createImageData(w, h);
        }
        var from = new Uint32Array(memory.buffer, ptr >>> 0, w * h);
        var to = new Uint32Array(image.data.buffer);
        for (var i = 0; i < from.length; i++) {
          var v = from[i];                       // 0xAARRGGBB -> bytes R,G,B,A
          to[i] = 0xff000000 | (v & 0x0000ff00) | ((v & 0xff) << 16) | ((v >>> 16) & 0xff);
        }
        ctx.putImageData(image, 0, 0);
      },
      dui_output: function (cursor, wanted, x, y, w, h) {
        canvas.style.cursor = CURSORS[cursor] || "default";
        ime.x = x; ime.y = y; ime.w = w; ime.h = h;
        if (!!wanted !== ime.wanted) {
          ime.wanted = !!wanted;
          // Changing inputmode needs a new focus to raise or drop a soft keyboard.
          field.inputMode = ime.wanted ? "text" : "none";
          field.blur();
          field.focus({ preventScroll: true });
        }
        if (!ime.composing) placeField();
      },
      dui_copy: function (ptr, len) {
        var value = text(ptr, len);
        if (navigator.clipboard) navigator.clipboard.writeText(value).catch(function (e) { console.warn(e); });
      },
      dui_open_url: function (ptr, len) {
        var url = text(ptr, len);
        if (/^(https?:|mailto:)/i.test(url)) root.open(url, "_blank", "noopener");
      },
    };

    function resize() {
      scale = root.devicePixelRatio || 1;
      var w = Math.max(1, Math.round(canvas.clientWidth * scale));
      var h = Math.max(1, Math.round(canvas.clientHeight * scale));
      input(function () { exports.dui_wasm_resize(w, h, Math.round(scale * 1000)); });
    }

    function at(e) {
      var r = canvas.getBoundingClientRect();
      return [Math.round((e.clientX - r.left) * scale), Math.round((e.clientY - r.top) * scale)];
    }

    function wire() {
      var BUTTON = [0, 2, 1];   // DOM left, middle, right -> DUI primary, middle, secondary
      canvas.addEventListener("pointermove", function (e) {
        if (!e.isPrimary) return;
        var p = at(e);
        input(function () { exports.dui_wasm_move(p[0], p[1], mods(e)); });
      });
      function button(e, down) {
        if (!e.isPrimary || BUTTON[e.button] === undefined) return;
        e.preventDefault();
        var p = at(e);
        if (down) {
          canvas.setPointerCapture(e.pointerId);
          field.focus({ preventScroll: true });
        }
        input(function () {
          exports.dui_wasm_move(p[0], p[1], mods(e));
          exports.dui_wasm_button(BUTTON[e.button], down ? 1 : 0, mods(e));
          if (!down && e.pointerType === "touch") exports.dui_wasm_leave();
        });
      }
      canvas.addEventListener("pointerdown", function (e) { button(e, true); });
      canvas.addEventListener("pointerup", function (e) { button(e, false); });
      canvas.addEventListener("pointercancel", function () {
        input(function () { exports.dui_wasm_button(0, 0, 0); exports.dui_wasm_leave(); });
      });
      canvas.addEventListener("pointerleave", function (e) {
        if (!e.buttons) input(function () { exports.dui_wasm_leave(); });
      });
      // Keep the focus in the field: a press on the canvas must not take it.
      canvas.addEventListener("mousedown", function (e) { e.preventDefault(); });
      canvas.addEventListener("contextmenu", function (e) { e.preventDefault(); });
      canvas.addEventListener("wheel", function (e) {
        e.preventDefault();
        var unit = e.deltaMode === 1 ? 16 : e.deltaMode === 2 ? canvas.clientHeight : 1;
        var p = at(e);
        input(function () {
          exports.dui_wasm_move(p[0], p[1], mods(e));
          exports.dui_wasm_wheel(Math.round(e.deltaX * unit * scale), Math.round(e.deltaY * unit * scale), mods(e));
        });
      }, { passive: false });

      function key(e, down) {
        // 229: the IME has the key; its text arrives through input / composition.
        if (e.isComposing || e.keyCode === 229) return;
        var code = keyCode(e);
        if (!code) return;
        var chord = e.ctrlKey || e.metaKey;
        // Ctrl+V stays with the browser: its paste event delivers the text.
        if (chord && code === 86) return;
        if ((NAMED[e.key] && e.key !== " ") || (chord && !e.altKey && (code === 65 || code === 67 || code === 88 || code === 89 || code === 90))) {
          e.preventDefault();
        }
        input(function () { exports.dui_wasm_key(code, down ? 1 : 0, mods(e)); });
      }
      field.addEventListener("keydown", function (e) { key(e, true); });
      field.addEventListener("keyup", function (e) { key(e, false); });
      field.addEventListener("compositionstart", function () { composing(true); placeField(); });
      field.addEventListener("compositionupdate", function () { setTimeout(placeField, 0); });
      field.addEventListener("compositionend", function (e) {
        composing(false);
        field.value = "";
        placeField();
        sendText(e.data, true);
      });
      field.addEventListener("input", function (e) {
        if (ime.composing || e.isComposing) return;
        var value = field.value;
        field.value = "";
        if (e.inputType === "deleteContentBackward") {   // soft keyboards send no key
          input(function () { exports.dui_wasm_key(5, 1, 0); exports.dui_wasm_key(5, 0, 0); });
        } else if (/^insert/.test(e.inputType) && e.inputType !== "insertLineBreak") {
          sendText(value, false);
        }
      });
      field.addEventListener("paste", function (e) {
        e.preventDefault();
        sendText(e.clipboardData.getData("text/plain"), false);
      });
      field.addEventListener("focus", function () { input(function () { exports.dui_wasm_focus(1); }); });
      field.addEventListener("blur", function () { input(function () { exports.dui_wasm_focus(0); }); });
      root.addEventListener("resize", resize);
    }

    return Promise.all([
      fetchBytes(options.wasm, false),
      options.font ? fetchBytes(options.font, true) : new Uint8Array(0),
      options.bold ? fetchBytes(options.bold, true) : new Uint8Array(0),
    ].concat((options.faces || []).map(function (u) { return u ? fetchBytes(u, true) : new Uint8Array(0); }))).then(function (files) {
      return WebAssembly.instantiate(files[0], { tigr: imports }).then(function (r) {
        exports = r.instance.exports;
        memory = exports.memory;
        try { exports._start(); } catch (e) { if (e !== SUSPEND) throw e; }
        var regular = files[1], bold = files[2];
        var loaded = regular.length > 0 && withBlocks([regular, bold], function (p) {
          return exports.dui_wasm_font(p[0], regular.length, p[1], bold.length);
        });
        if (!loaded) console.warn("DaoMaiUI: no usable TrueType font; the bitmap font has no Vietnamese");
        else if (root.FontFace) {
          // The same face for the composition preview.
          new FontFace("dui-font", regular).load().then(function (f) { document.fonts.add(f); }, function () {});
        }
        files.slice(3).forEach(function (face, kind) {
          if (face.length && exports.dui_wasm_face) withBlocks([face], function (p) { return exports.dui_wasm_face(kind, p[0], face.length); });
        });
        resize();
        wire();
        field.focus({ preventScroll: true });
        if (exports.dui_wasm_remote && options.remote) remoteConnect(options.remote);
        if (exports.dui_wasm_mcp && options.mcp) mcpConnect(options.mcp);
        return {
          fontLoaded: !!loaded,
          memoryBytes: function () { return memory.buffer.byteLength; },
          setFrame: function (streamId, width, height, rgba) {
            var id = encoder.encode(streamId);
            input(function () {
              withBlocks([id, rgba], function (p) {
                exports.dui_wasm_video_frame(p[0], id.length, width, height, p[1]);
              });
            });
          },
        };
      });
    }).catch(function (e) { fail(e); throw e; });
  }

  root.duiWasm = { start: start };
})(window);
