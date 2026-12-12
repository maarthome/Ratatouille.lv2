
function (event, funcs)
{
    function set_path (icon, role, value, empty)
    {
        var target = icon.find ('[ratatouille-role=' + role + ']');
        if (!value || value == 'None')
            target.text (empty);
        else
            target.text (value.split('\\').pop().split('/').pop().substring(0, 48));
    }

    // Folder navigation over MOD's flat file list. The option rows stay in the
    // DOM with their handlers intact and are shown per folder; the folder rows
    // are ours.
    function setup_browser (icon)
    {
        var q = window.jQuery || window.$;
    var ALLTYPES = 'nammodel,aidadspmodel,nam,aidiax,json,ir,cabsim,wav,audio,audioloop,audiotrack,audiosample,speakercab,midiclip,h2drumkit,sf2,sfz,audiorecording';
        if (!q) return;
        icon.find ('.mod-enumerated').each (function () {
            var list = q(this).find ('.mod-enumerated-list');
            var opts = list.find ('[mod-role=enumeration-option]');
            if (opts.length == 0 || list.attr ('data-browser') == '1') return;
            list.attr ('data-browser', '1');

            var extra_dirs = {};
            var root = null;
            opts.each (function () {
                var p = q(this).attr ('mod-parameter-value') || '';
                var d = p.substring (0, p.lastIndexOf ('/'));
                q(this).attr ('data-dir', d);
                if (root === null) { root = d; return; }
                while (root.length && d != root && d.substring (0, root.length + 1) != root + '/')
                    root = root.substring (0, root.lastIndexOf ('/'));
            });
            if (root === null) return;

            function add_row (label, dir)
            {
                q('<div class="mod-browser-row"></div>').text (label)
                    .on ('mousedown click', function (e) {
                        e.stopPropagation ();
                        e.preventDefault ();
                        render (dir);
                    })
                    .prependTo (list);
            }

            function render (dir)
            {
                list.find ('.mod-browser-row').remove ();
                var subs = {};
                opts.each (function () {
                    var o = q(this), d = o.attr ('data-dir');
                    if (d == dir) { o.show (); return; }
                    o.hide ();
                    if (d.substring (0, dir.length + 1) == dir + '/')
                        subs[d.substring (dir.length + 1).split ('/')[0]] = true;
                });
                // folders mod-ui knows from other file types, so the tree reads
                // the same here as on the pedal's own display
                for (var full in extra_dirs)
                    if (full.substring (0, dir.length + 1) == dir + '/')
                        subs[full.substring (dir.length + 1).split ('/')[0]] = true;
                var names = Object.keys (subs).sort (function (a, b) {
                    return a.toLowerCase () > b.toLowerCase () ? 1 : -1;
                });
                for (var i = names.length - 1; i >= 0; i--)
                    add_row ('/' + names[i], dir + '/' + names[i]);
                if (dir != root)
                    add_row ('.. (up)', dir.substring (0, dir.lastIndexOf ('/')));
            }

            render (root);

            q.getJSON ('/files/list?types=' + encodeURIComponent (ALLTYPES), function (data) {
                var files = (data && data.files) || [];
                for (var i = 0; i < files.length; i++) {
                    var d = (files[i].fullname || '');
                    d = d.substring (0, d.lastIndexOf ('/'));
                    while (d.length > root.length && d.substring (0, root.length + 1) == root + '/') {
                        extra_dirs[d] = true;
                        d = d.substring (0, d.lastIndexOf ('/'));
                    }
                }
                render (root);
            });
        });
    }

    if (event.type == 'start')
    {
        try { setup_browser (event.icon); } catch (e) { }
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
