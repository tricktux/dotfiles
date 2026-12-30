return require('plugin.snippets').templates({
  { 'project', 'C++ executable project', [[
    cmake_minimum_required(VERSION ${1:3.20})
    project(${2:app} LANGUAGES CXX)

    add_executable($2 ${3:main.cpp})
    target_compile_features($2 PRIVATE cxx_std_${4|20,17,23|})]] },
  { 'link', 'Target link libraries', 'target_link_libraries(${1:app} ${2|PRIVATE,PUBLIC,INTERFACE|} ${3:library})' },
})
