///|
/// Reads ServiceRoot.AccountService as a generic Resource. Nil links yield Null.
/// Id-bearing inline content is consumed once; later calls on the same root use GET.
/// Does not change authentication policy.
pub async fn Client::account_service(
  self : Client,
  root : Resource,
) -> Field[Resource] {
  self.resolved_service_resource(root, "AccountService")
}

///|
/// Follows AccountService.Accounts using GoFish Link selection and typed collection reads.
/// Missing/null/empty links and empty results yield nil items. Service order, duplicates,
/// inline members and successful items alongside per-URI failures are retained.
/// Callers migrating from Field[Array[ManagerAccount]] read result.items and result.failures.
pub async fn Client::accounts(
  self : Client,
  service : Resource,
) -> TypedCollection[ManagerAccount] {
  let path = match service.json {
    { "Accounts": value, .. } => collection_link(value)
    _ => ""
  }
  self.list_referenced_manager_accounts(path)
}

///|
/// Follows AccountService.Roles with the same partial-result contract as accounts.
/// Does not infer effective privileges or follow AlternateRoleId.
///
/// ```mbt check
/// test {
///   let read = async fn(
///     client : @moonredfish.Client,
///     service : @moonredfish.Resource,
///   ) {
///     let accounts = client.accounts(service)
///     ignore(accounts.items)
///     ignore(accounts.failures)
///     let roles = client.roles(service)
///     ignore(roles.items)
///     ignore(roles.failures)
///   }
///   ignore(read)
/// }
/// ```
pub async fn Client::roles(
  self : Client,
  service : Resource,
) -> TypedCollection[Role] {
  let path = match service.json {
    { "Roles": value, .. } => collection_link(value)
    _ => ""
  }
  self.list_referenced_roles(path)
}

///|
/// Follows ManagerAccount.Links.Role only; never guesses a path from RoleId.
/// Missing/null/empty links yield Null (Go nil); inspect account.json for presence.
/// Link selects nonempty @odata.id, then href. Inline data does not replace GET.
pub async fn Client::account_role(
  self : Client,
  account : Resource,
) -> Field[Role] {
  let path = match read_field(account.json, "Links", object_value) {
    Value({ "Role": value, .. }) => collection_link(value)
    _ => ""
  }
  if path == "" {
    Null
  } else {
    let budget = ReadBudget::{ remaining: self.max_total_response_bytes, }
    Value(
      @async.with_timeout(
        self.operation_timeout_ms,
        async fn() { self.read_resource(path, budget~).role() },
        error=OperationTimeout,
      ),
    )
  }
}
