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
test "a report filter keeps the rule active outside one location" {
  let rule = @core.Rule("project/one", ctx => {
    @core.Listener(on_expr=expr => {
      if expr is Constant(c=Int("1"), loc~) {
        (ctx.report)(loc, "One remains")
        (ctx.report_fix)(loc, "Use two", "2")
      }
    })
  }).filter_reports(
    (ctx, loc) => ctx.path != "a.mbt" || loc.start.lnum != 1,
    revision="1",
  )
  let config = @core.Config().with_rule(rule)
  let source = "let a = 1\nlet b = 1\n"
  let findings = config.lint(path="a.mbt", source~)
  assert_eq(findings.map(d => (d.rule_id, d.loc.start.lnum)), [
    (Some("project/one"), 2),
    (Some("project/one"), 2),
  ])
  assert_eq(config.lint(path="other.mbt", source~).length(), 4)
  let fixed = config.fix(path="a.mbt", source~)
  assert_eq(fixed.applied, 1)
  assert_eq(fixed.source, "let a = 1\nlet b = 2\n")
  assert_true(fixed.diagnostics.is_empty())
}
