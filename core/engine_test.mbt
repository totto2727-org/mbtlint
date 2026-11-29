///|
test "native rules see real nested AST nodes and keep mbtx body positions" {
  let rule = @core.Rule("project/no-print", ctx => {
    @core.Listener(on_expr=expr => {
      if expr
        is Apply(
          func=Ident(id={ name: Ident(name="println"), .. }, ..),
          loc~,
          ..
        ) {
        (ctx.report)(loc, "Use the project logger.")
      }
    })
  })
  let source = "---\nimport {}\n---\nfn main {\n  if true { println(1) }\n}"
  let config = @core.Config().with_rule(rule).with_rule(rule, severity=Warning)
  let findings = config.lint(path="lint.mbtx", source~)
  assert_eq(findings.length(), 1)
  assert_eq(
    Show::to_string(findings[0]),
    "lint.mbtx:5:13: warning [project/no-print] Use the project logger.",
  )
  assert_true(
    config.without_rule(rule.id).lint(path="lint.mbtx", source~).is_empty(),
  )
  assert_eq(config.lint(path="lint.mbtx", source~).length(), 1)
}

///|
test "a parser failure is reported even without rules and does not invoke a rule" {
  let calls = Ref(0)
  let config = @core.Config().with_rule(
    @core.Rule("unreachable", _ => {
      calls.val += 1
      @core.Listener()
    }),
  )
  let findings = config.lint(path="broken.mbt", source="fn {")
  assert_eq(calls.val, 0)
  assert_true(!findings.is_empty())
  for d in findings {
    assert_true(d.rule_id is None && d.severity == Error)
    assert_eq(d.path, "broken.mbt")
  }
}

///|
fn report_one(id : String) -> @core.Rule {
  @core.Rule(id, ctx => {
    @core.Listener(on_expr=expr => {
      if expr is Constant(c=Int("1"), loc~) {
        (ctx.report)(loc, "One remains")
        (ctx.report_fix)(loc, "Use two", "2")
      }
    })
  })
}

///|
test "line ignores only suppress one rule on one physical line" {
  let config = @core.Config()
    .with_rule(report_one("project/one"))
    .with_rule(report_one("project/one-more"), severity=Warning)
  let source =
    #|let before = 1
    #|// mbtlint-ignore-next-line project/one -- approved 🌙
    #|let next = 1
    #|let after = 1
    #|let same = 1 // mbtlint-ignore-line project/one -- approved
    #|// mbtlint-ignore-next-line project/one -- only the blank line
    #|
    #|let after_gap = 1
  let findings = config.lint(path="a.mbt", source~)
  let errors = findings.filter(d => d.severity == Error)
  let warnings = findings.filter(d => d.severity == Warning)
  assert_eq(errors.map(d => d.loc.start.lnum), [1, 1, 4, 4, 8, 8])
  assert_eq(warnings.map(d => d.loc.start.lnum), [1, 1, 3, 3, 4, 4, 5, 5, 8, 8])
  let fixed = config.without_rule("project/one-more").fix(path="a.mbt", source~)
  assert_eq(fixed.applied, 3)
  assert_eq(
    fixed.source,
    source
    .replace(old="before = 1", new="before = 2")
    .replace(old="after = 1", new="after = 2")
    .replace(old="after_gap = 1", new="after_gap = 2"),
  )
  assert_true(fixed.diagnostics.is_empty())
}

///|
test "line ignores use a multiline diagnostic's primary start line" {
  let config = @core.Config().with_rule(
    @core.Rule("project/decl", ctx => {
      @core.Listener(on_decl=decl => (ctx.report)(decl.loc(), "Declaration"))
    }),
  )
  let source =
    #|let first = (
    #|  1 // mbtlint-ignore-line project/decl -- inside the declaration
    #|)
    #|// mbtlint-ignore-next-line project/decl -- before the declaration
    #|let second = (
    #|  1
    #|)
  let findings = config.lint(path="a.mbt", source~)
  assert_eq(findings.map(d => (d.loc.start.lnum, d.loc.end.lnum)), [(1, 3)])
}

///|
test "only complete directives in ordinary line comments suppress reports" {
  let config = @core.Config().with_rule(report_one("project/one"))
  let source =
    #|fn f() {
    #|  check("// mbtlint-ignore-line project/one -- string", 1)
    #|  let _text =
    #|    #|// mbtlint-ignore-next-line project/one -- multiline string
    #|  check(1)
    #|  /// mbtlint-ignore-next-line project/one -- doc comment
    #|  check(1)
    #|  // mbtlint-ignore-next-line project/one
    #|  check(1)
    #|  // mbtlint-ignore-next-line project/one -- <blank>
    #|  check(1)
    #|  // mbtlint-ignore-next-line project/one project/other -- not a single ID
    #|  check(1)
    #|  // mbtlint-ignore-next-line * -- not a wildcard
    #|  check(1)
    #|  // See // mbtlint-ignore-next-line project/one -- not a directive
    #|  check(1)
    #|}
  let findings = config.lint(
    path="a.mbt",
    source=source.replace(old="<blank>", new=""),
  )
  assert_eq(findings.map(d => d.loc.start.lnum), [
    2, 2, 5, 5, 7, 7, 9, 9, 11, 11, 13, 13, 15, 15, 17, 17,
  ])
  assert_true(findings.all(d => d.rule_id == Some("project/one")))
}

///|
test "line ignores preserve mbtx body coordinates with a CRLF header and BOM" {
  let config = @core.Config().with_rule(report_one("project/one"))
  let source = [
    "\u{FEFF}---", "// 🌙", "---", "// mbtlint-ignore-next-line project/one -- first body declaration",
    "let a = 1", "let b = 1", "",
  ].join("\r\n")
  let findings = config.lint(path="a.mbtx", source~)
  assert_eq(findings.map(d => d.loc.start.lnum), [6, 6])
  assert_eq(
    config.fix(path="a.mbtx", source~).source,
    source.replace(old="b = 1", new="b = 2"),
  )
}

///|
test "source directives cannot hide parser failures" {
  let config = @core.Config().with_rule(report_one("parse"))
  let sources = [
    "// mbtlint-ignore-next-line parse -- never a lint rule\nfn {\n", "/*\n// mbtlint-ignore-next-line parse -- not a MoonBit block comment\n*/\nlet a = 1\n",
  ]
  for source in sources {
    let findings = config.lint(path="broken.mbt", source~)
    assert_false(findings.is_empty())
    assert_true(findings.all(d => d.rule_id is None && d.fix is None))
  }
}
