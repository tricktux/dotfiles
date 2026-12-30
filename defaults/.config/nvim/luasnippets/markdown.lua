return require('plugin.snippets').templates({
  { 'hdr', 'Section with bullet', '## ${1:Title}\n\n- $0' },
  { 't', 'Task with owner', '- [ ] @${1:owner} ${2:description}' },
  { 'cb', 'Fenced code block', '```${1:language}\n$0\n```' },
  { 'wiki', 'Obsidian wiki link', '[[${1:note}]]' },
  { 'mtg', 'Meeting notes', [[
    ## ${1:Meeting} — $CURRENT_YEAR-$CURRENT_MONTH-$CURRENT_DATE

    ### Notes

    - $2

    ### Actions

    - [ ] $0]] },
  { 'desc', 'Description prompts', [[
    ## What?
    $1

    ## Who?
    $2

    ## Where?
    $3

    ## When?
    $4

    ## How?
    $5

    ## Why?
    $0]] },
  { 'feedback', 'Peer feedback', [[
    In my experience working with ${1:Person}, ${2|they usually complete,they always complete,they rarely complete|} assigned tasks.
    I would rate the quality of the work ${3:4}/5. ${4:Delivery and accuracy}

    ${5:Example}]] },
  { 'author', 'Pandoc YAML header', [[
    ---
    title: "$TM_FILENAME_BASE"
    subtitle: "${1:Document description}"
    author: Reinaldo Molina
    email: "$2"
    date: $CURRENT_YEAR-$CURRENT_MONTH-$CURRENT_DATE
    geometry: margin=0.8in
    toc: false
    lot: false
    lof: false
    linestretch: 1.5
    fontsize: 12pt
    caption-justification: centering
    titlepage: false
    titlepage-color: "06386e"
    titlepage-text-color: "ffffff"
    titlepage-rule-color: "ffffff"
    titlepage-rule-height: 1
    _bibliography: book.bib
    link-citations: true
    ---

    $0]] },
  { 'scr', 'SCR checklist', [[
    ## ${1:SCR Number}

    - $CURRENT_YEAR-$CURRENT_MONTH-$CURRENT_DATE $CURRENT_HOUR:$CURRENT_MINUTE
    - ${2:CSCI Version}
    - Title: ${3:Title}
    - Description: ${4:Description}
    - Found In: $1
    - Customer Report Problem:
        Notify: ${5: Who is the lead?}
        Integrated Product Delivery and Support (IPDS) Phase:
        (${6:2=Concept}, ${7:3=Planning},${8:4=Development},
        ${9:5=Verification},${10:6=Production})
        Type Of Change:
        (${11:Requirements}, ${12:Design}, ${13:Implementation}, ${14:Test},
        ${15:Documentation}, ${16:Other})
    - Analysis: ${17:Analysis}
    - Implementation: ${18:Implementation}
    - Verification: Please see attached STD&R
    - [ ] Create SCR in CC
    - [ ] In Progress? Is it opened?
    - [ ] Implement in code
    - [ ] Put in each source file the header thing with SCR number
    - [ ] Send to L for review
    - [ ] Take care of L reviews
    - [ ] Create STDR
    - [ ] Move STDR to SCR folder.
    - [ ] Put in the folder a pdf version of the SCR
    - [ ] Update help
    - [ ] Upload Code to Official Version Control]] },
})
