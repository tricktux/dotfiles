return require('plugin.snippets').templates({
  { 'filehdr', 'File header', [[
    $LINE_COMMENT File: $TM_FILENAME
    $LINE_COMMENT Description: ${1:description}
    $LINE_COMMENT Author: Reinaldo Molina
    $LINE_COMMENT Email: $2
    $LINE_COMMENT Revision: ${3:0.0.0}
    $LINE_COMMENT Created: $CURRENT_YEAR-$CURRENT_MONTH-$CURRENT_DATE $CURRENT_HOUR:$CURRENT_MINUTE
    $LINE_COMMENT Last Modified: $CURRENT_YEAR-$CURRENT_MONTH-$CURRENT_DATE $CURRENT_HOUR:$CURRENT_MINUTE]] },
})
