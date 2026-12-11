
function (event, funcs)
{
    function set_path (icon, role, value, empty)
    {
        var target = icon.find ('[ratatouille-role=' + role + ']');
        if (value == 'None')
            target.text (empty);
        else
            target.text (value.split('\\').pop().split('/').pop().substring(0, 48));
    }

    if (event.type == 'change')
    {
        var base = 'urn:brummer:ratatouille#';
        if (event.uri == base + 'Neural_Model')
            set_path (event.icon, 'SlotA', event.value, '-- choose a NAM/AIDA-X model --');
        else if (event.uri == base + 'Neural_Model1')
            set_path (event.icon, 'SlotB', event.value, '-- choose a NAM/AIDA-X model --');
        else if (event.uri == base + 'irfile')
            set_path (event.icon, 'IrA', event.value, '-- choose an IR file --');
        else if (event.uri == base + 'irfile1')
            set_path (event.icon, 'IrB', event.value, '-- choose an IR file --');
        else if (event.symbol == 'ms_latency')
            event.icon.find ('[ratatouille-role=latency]').text (event.value.toFixed(2) + ' ms');
        else if (event.symbol == 'Xrun')
            event.icon.find ('[ratatouille-role=xruns]').text (event.value);
    }
}
