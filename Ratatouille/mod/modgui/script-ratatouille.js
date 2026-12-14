
function (event, funcs)
{
    function set_path (icon, role, value, empty)
    {
        var target = icon.find ('[ratatouille-role=' + role + ']');
        target.attr ('data-path', value || '');
        if (!value || value == 'None')
            target.text (empty);
        else
            target.text (value.split('\\').pop().split('/').pop().substring(0, 48));
    }

    // mod-ui numbers effect.parameters over every patch property the plugin
    // has, so one new non-file property upstream shifts every file row into
    // the wrong slot -- or off the plate altogether, which is what happened to
    // the IR rows here. Each row is placed by its own property instead.
    var SLOTS = {
        'Neural_Model':  ['file0', 'SlotA'],
        'Neural_Model1': ['file1', 'SlotB'],
        'irfile':        ['file2', 'IrA'],
        'irfile1':       ['file3', 'IrB']
    };

    function place_files (icon)
    {
        var q = window.jQuery || window.$;
        if (!q) return;
        icon.find ('.file-slot').each (function () {
            var g = q(this);
            var uri = g.find ('.mod-enumerated').attr ('mod-parameter-uri') || '';
            var slot = SLOTS[uri.split ('#').pop ()];
            if (!slot) return;          // a property this plate has no room for
            g.addClass (slot[0]).show ();
            g.find ('.mod-enumerated-selected').attr ('ratatouille-role', slot[1]);
        });
    }

    // Folder browsing over MOD's flat file list, plus the folder button that
    // opens it: the native UI's folder button opens a file browser, so this one
    // opens the list on the folder of the loaded file.
    //
    // MOD's own option rows stay in the DOM with their handlers intact and are
    // shown per folder; the folder rows and the folder buttons are ours. Paths
    // arrive with the host's separator, '\' on MOD Desktop for Windows and '/'
    // on the pedal, so every path is normalised before it is used as a tree key.
    function setup_browser (icon)
    {
        var q = window.jQuery || window.$;
        var ALLTYPES = 'nammodel,aidadspmodel,nam,aidiax,json,ir,cabsim,wav,audio,audioloop,audiotrack,audiosample,speakercab,midiclip,h2drumkit,sf2,sfz,audiorecording';
        if (!q || icon.attr ('data-browser') == '1') return;
        icon.attr ('data-browser', '1');

        function clean (p) { return (p || '').replace (/^dir:\/\//, '').replace (/\\/g, '/'); }
        function up (p) { var i = p.lastIndexOf ('/'); return i < 0 ? '' : p.substring (0, i); }

        var leaves = {}, known = {}, groups = [], root = null;

        icon.find ('.mod-enumerated').each (function () {
            var e = q(this), list = e.find ('.mod-enumerated-list');
            var opts = list.find ('[mod-role=enumeration-option]');
            if (opts.length == 0) return;
            opts.each (function () {
                var o = q(this), raw = o.attr ('mod-parameter-value') || '';
                if (raw.indexOf ('dir://') == 0)
                {
                    // mod-ui lists the folders as well; they are the tree here,
                    // not entries to pick
                    o.attr ('data-kind', 'dir');
                    leaves[clean (raw)] = true;
                }
                else if (/^[a-z0-9+.-]+:\/\//i.test (raw))
                    o.attr ('data-kind', 'special');     // MOD's own 'Browse tones'
                else
                {
                    o.attr ('data-kind', 'file');
                    o.attr ('data-dir', up (clean (raw)));
                    o.attr ('data-base', o.text ().replace (/^\s+|\s+$/g, ''));
                    leaves[up (clean (raw))] = true;
                }
            });
            groups.push ({e: e, list: list, opts: opts,
                          sel: e.find ('.mod-enumerated-selected'), dir: null});
        });
        if (groups.length == 0) return;

        // one tree for the whole pedal, so every row browses the same structure
        for (var d in leaves)
        {
            if (root === null) { root = d; continue; }
            while (root.length && d != root && d.substring (0, root.length + 1) != root + '/')
                root = up (root);
        }
        if (!root) return;
        var uf = root.toLowerCase ().indexOf ('/user-files');
        if (uf > 0) root = root.substring (0, uf + 11);

        function note (dir)
        {
            var c = dir, fresh = false;
            while (c.length > root.length && c.indexOf (root + '/') == 0)
            {
                if (!known[c]) { known[c] = true; fresh = true; }
                c = up (c);
            }
            return fresh;
        }
        for (var l in leaves) note (l);

        function add_row (g, label, dir)
        {
            q('<div class="mod-browser-row"></div>').text (label)
                .on ('mousedown click', function (ev) {
                    ev.stopPropagation ();
                    ev.preventDefault ();
                    render (g, dir);
                })
                .prependTo (g.list);
        }

        function render (g, dir)
        {
            g.dir = dir;
            g.list.find ('.mod-browser-row').remove ();
            g.opts.each (function () {
                var o = q(this), k = o.attr ('data-kind');
                if (k == 'special') { o.show (); return; }
                if (k == 'dir') { o.hide (); return; }
                var d = o.attr ('data-dir');
                if (d == dir)
                    o.text (o.attr ('data-base')).show ();
                else if (d.substring (0, dir.length + 1) == dir + '/')
                    // further down the tree: still listed, with the way to it,
                    // so the list at the top holds every file there is and the
                    // folder rows only narrow it
                    o.text (d.substring (dir.length + 1) + '/' + o.attr ('data-base')).show ();
                else
                    o.hide ();
            });
            var names = [];
            for (var f in known)
                if (up (f) == dir) names.push (f.substring (dir.length + 1));
            names.sort (function (a, b) { return a.toLowerCase () > b.toLowerCase () ? 1 : -1; });
            for (var i = names.length - 1; i >= 0; i--)
                add_row (g, '/' + names[i], dir + '/' + names[i]);
            if (dir != root)
                add_row (g, '.. (up)', up (dir));
        }

        function dir_of (g)
        {
            var d = up (clean (g.sel.attr ('data-path') || ''));
            while (d.length > root.length && !known[d]) d = up (d);
            return (d == root || known[d]) ? d : root;
        }

        for (var i = 0; i < groups.length; i++) (function (g) {
            q('<div class="mod-folder-btn" title="Browse folders"></div>')
                .on ('mousedown', function (ev) {
                    ev.stopPropagation ();
                    ev.preventDefault ();
                    if (g.list.is (':visible')) { g.list.hide (); return; }
                    render (g, dir_of (g));
                    g.list.show ();
                })
                .on ('click dblclick', function (ev) {
                    ev.stopPropagation ();
                    ev.preventDefault ();
                })
                .appendTo (g.e.parent ());
            render (g, root);
        }) (groups[i]);

        // a list opened by the folder button closes again on a click elsewhere
        q(document).on ('mousedown', function (ev) {
            for (var i = 0; i < groups.length; i++)
                if (groups[i].list.is (':visible')
                    && !q.contains (groups[i].e.parent ()[0], ev.target))
                    groups[i].list.hide ();
        });

        // folders mod-ui knows from other file types, so the tree reads the
        // same here as on the pedal's own display
        q.getJSON ('/files/list?types=' + encodeURIComponent (ALLTYPES), function (data) {
            var files = (data && data.files) || [], fresh = false;
            for (var i = 0; i < files.length; i++)
                if (note (up (clean (files[i].fullname || ''))))
                    fresh = true;
            if (fresh)
                for (var j = 0; j < groups.length; j++)
                    render (groups[j], groups[j].dir || root);
        });
    }

    if (event.type == 'start')
    {
        try { place_files (event.icon); setup_browser (event.icon); } catch (e) { }
    }
    else if (event.type == 'change')
    {
        var base = 'urn:brummer:ratatouille#';
        if (event.uri == base + 'Neural_Model')
            set_path (event.icon, 'SlotA', event.value, 'None');
        else if (event.uri == base + 'Neural_Model1')
            set_path (event.icon, 'SlotB', event.value, 'None');
        else if (event.uri == base + 'irfile')
            set_path (event.icon, 'IrA', event.value, 'None');
        else if (event.uri == base + 'irfile1')
            set_path (event.icon, 'IrB', event.value, 'None');
        else if (event.symbol == 'ms_latency')
            event.icon.find ('[ratatouille-role=latency]').text (event.value.toFixed(2) + ' ms');
        else if (event.symbol == 'Xrun')
            event.icon.find ('[ratatouille-role=xruns]').text (event.value);
    }
}
