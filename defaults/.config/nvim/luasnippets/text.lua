return require('plugin.snippets').templates({
  { 's', 'Signature', '${1:Regards},\nReinaldo Molina' },
  { 'h', 'Greeting', 'Hi ${1:Juanito},' },
  { 'd', 'Day and time', '$CURRENT_DAY_NAME_SHORT $CURRENT_MONTH_NAME_SHORT $CURRENT_DATE $CURRENT_YEAR $CURRENT_HOUR:$CURRENT_MINUTE' },
})
