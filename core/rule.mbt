///|
/// Determines whether a finding fails the CLI check.
#derive(Eq)
pub(all) enum Severity {
  Warning
  Error
}

///|
/// A lint or parse finding and its optional replacement edit.
pub struct Diagnostic {
  path : String
  rule_id : String?
  severity : Severity
  loc : @basic.Location
  message : String
  fix : Edit?
}

///|
pub impl Show for Diagnostic with fn output(self, logger) {
  let level = match self.severity {
    Warning => "warning"
    Error => "error"
  }
  let id = self.rule_id.unwrap_or("parse")
  logger.write_string(
    "\{self.path}:\{self.loc.start.lnum}:\{self.loc.start.column()}: \{level} [\{id}] \{self.message}",
  )
}

///|
/// One context per rule per file. The engine supplies the path, rule ID and severity on report.
pub struct Context {
  path : String
  source : String
  program : @list.List[@syntax.Impl]
  report : (@basic.Location, String) -> Unit
  report_fix : (@basic.Location, String, String) -> Unit
  priv offsets : LazyOffsets
}

///|
/// Return the original text at an official parser location in this file.
pub fn Context::text(self : Context, loc : @basic.Location) -> String? {
  guard self.offsets.range(path=self.path, source=self.source, loc~)
    is Some((start, end)) else {
    return None
  }
  Some(self.source[start:end].to_owned())
}

///|
/// Callbacks that run for each declaration and expression in a file.
pub struct Listener {
  on_decl : ((@syntax.Impl) -> Unit)?
  on_expr : ((@syntax.Expr) -> Unit)?
}

///|
/// Create a listener with either callback or both.
pub fn Listener::Listener(
  on_decl? : (@syntax.Impl) -> Unit,
  on_expr? : (@syntax.Expr) -> Unit,
) -> Listener {
  { on_decl, on_expr, }
}

///|
/// A named lint rule that creates a fresh listener for each parsed file.
pub struct Rule {
  id : String
  revision : String?
  create : (Context) -> Listener
}

///|
/// Set a revision if the rule has deterministic results that can be cached.
pub fn Rule::Rule(
  id : String,
  create : (Context) -> Listener,
  revision? : String,
) -> Rule {
  { id, revision, create, }
}

///|
/// Keep only the reports and fixes accepted by a deterministic predicate.
/// Change `revision` when the predicate or its captured inputs change.
pub fn Rule::filter_reports(
  self : Rule,
  keep : (Context, @basic.Location) -> Bool,
  revision~ : String,
) -> Rule {
  let revision = self.revision.map(base => {
    @json.to_json((base, revision)).stringify()
  })
  Rule(self.id, revision?, ctx => {
    (self.create)({
      ..ctx,
      report: (loc, message) => if keep(ctx, loc) { (ctx.report)(loc, message) },
      report_fix: (loc, message, replacement) => {
        if keep(ctx, loc) {
          (ctx.report_fix)(loc, message, replacement)
        }
      },
    })
  })
}

///|
/// An ordered set of enabled rules and their severities.
pub struct Config {
  priv rules : Array[(Rule, Severity)]
}

///|
/// Start without rules. Syntax errors are always reported.
pub fn Config::Config() -> Config {
  { rules: [], }
}

///|
/// Return a new configuration. The last registration of an ID wins.
pub fn Config::with_rule(
  self : Config,
  rule : Rule,
  severity~ : Severity = Error,
) -> Config {
  let rules = self.rules.filter(entry => entry.0.id != rule.id)
  rules.push((rule, severity))
  { rules, }
}

///|
/// Return a new configuration without the specified rule ID.
pub fn Config::without_rule(self : Config, id : String) -> Config {
  { rules: self.rules.filter(entry => entry.0.id != id), }
}
