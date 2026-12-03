local bot = GetBot()

local J = require( GetScriptDirectory() .. '/FunLib/jmz_func' )

if J.IsMeepoClone(bot)
or bot:HasModifier('modifier_arc_warden_tempest_double')
then

function GetDesire()
    return BOT_MODE_DESIRE_NONE
end

end
