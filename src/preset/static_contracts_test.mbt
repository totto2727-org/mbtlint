///|
test "recommended enables static contracts and a severity override leaves other rules alone" {
  let source =
    #|fn read_config() -> String { try read() catch { _ => "" } }
    #|fn try_read_config() -> String { abort("cannot read") }
    #|fn parse_config(value : String) -> String { println(value); value }
  let base = @core.Config()
  assert_eq(base.lint(path="sample.mbt", source~).length(), 0)
  let config = @preset.recommended()
  let findings = config.lint(path="sample.mbt", source~)
  assert_eq(
    findings.map(d => (d.rule_id, d.severity is Error, d.fix is None)),
    [
      (Some("catch-hides-failure"), true, true),
      (Some("safe-name-is-safe"), true, true),
      (Some("no-panic"), true, true),
      (Some("pure-name-is-pure"), true, true),
    ],
  )
  let overridden = config
    .with_rule(@rule.safe_name_is_safe(), severity=Warning)
    .lint(path="sample.mbt", source~)
  assert_eq(overridden.map(d => d.rule_id), findings.map(d => d.rule_id))
  assert_eq(overridden.filter(d => d.severity is Warning).map(d => d.rule_id), [
    Some("safe-name-is-safe"),
  ])
}
