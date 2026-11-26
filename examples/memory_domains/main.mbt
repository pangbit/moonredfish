///|
fn[T] reported(
  read : () -> @moonredfish.Field[T] raise @moonredfish.RedfishError,
  render : (T) -> String,
) -> String {
  let field = read() catch { _ => return "unreadable" }
  match field {
    Missing => "not reported"
    Null => "null"
    Value(value) => render(value)
  }
}

///|
fn quoted(value : String) -> String {
  Json::string(value).stringify()
}

///|
fn status_text(status : @moonredfish.Field[@moonredfish.Health]) -> String {
  match status {
    Missing => "not reported"
    Null => "null"
    Value(s) => {
      let state = reported(() => s.state, quoted)
      let health = reported(() => s.health, quoted)
      let rollup = reported(() => s.health_rollup, quoted)
      "State=\{state} | Health=\{health} | HealthRollup=\{rollup}"
    }
  }
}

///|
fn capacity(value : @moonredfish.Field[Int64]) -> String {
  match value {
    Missing => "not reported"
    Null => "null"
    Value(mib) => "\{mib} MiB"
  }
}

///|
fn dimm_reference(
  field : @moonredfish.Field[String],
  archive : @snapshot_archive.SnapshotArchive,
) -> String {
  match field {
    Missing => "not reported"
    Null => "null"
    Value(uri) if !archive.resources.contains(uri) => uri + " (not captured)"
    Value(uri) => uri
  }
}

///|
fn print_interleave(
  chunk : @moonredfish.MemoryChunk,
  archive : @snapshot_archive.SnapshotArchive,
) -> Unit {
  let sets = chunk.interleave_sets() catch {
    _ => {
      println("      InterleaveSets | unreadable")
      return
    }
  }
  match sets {
    Missing => println("      InterleaveSets | not reported")
    Null => println("      InterleaveSets | null")
    Value([]) => println("      InterleaveSets | empty")
    Value(rows) =>
      for row in rows {
        match row {
          Value(entry) => {
            let dimm = dimm_reference(entry.memory_uri, archive)
            println(
              "      Interleave | DIMM=\{dimm} | region size=\{capacity(entry.size_mib)}",
            )
          }
          Missing | Null => println("      Interleave | no entry")
        }
      }
  }
}

///|
fn[T] print_collection_status(
  label : String,
  collection : @moonredfish.TypedCollection[T],
  archive : @snapshot_archive.SnapshotArchive,
) -> Unit {
  let failed = collection.failures.keys().to_array()
  failed.sort_by(String::lexical_compare)
  for uri in failed {
    let detail = match collection.failures.get(uri) {
      Some(@moonredfish.HttpStatus(404)) if !archive.resources.contains(uri) =>
        "not captured"
      _ => "unreadable"
    }
    println("\{label} \{uri} | \{detail}")
  }
  if failed.is_empty() && collection.items.value().unwrap_or([]).is_empty() {
    println("\{label} | no members returned")
  }
}

///|
async fn print_domain(
  domain : @moonredfish.MemoryDomain,
  client : @moonredfish.Client,
  archive : @snapshot_archive.SnapshotArchive,
) -> Unit {
  println(
    "  Domain \{domain.resource.uri} | size=\{capacity(domain.memory_size_mib)}",
  )
  let mirroring = reported(() => domain.allows_mirroring(), b => b.to_string())
  let sparing = reported(() => domain.allows_sparing(), b => b.to_string())
  println(
    "    Domain capabilities | AllowsMirroring=\{mirroring} | AllowsSparing=\{sparing}",
  )
  println("    Domain status | \{status_text(domain.status)}")
  if domain.resource.link("MemoryChunks") is None {
    println("    MemoryChunks | no collection declared")
    return
  }
  let chunks = domain.memory_chunks(client)
  for chunk in chunks.items.value().unwrap_or([]) {
    println(
      "    Chunk \{chunk.resource.uri} | size=\{capacity(chunk.size_mib)}",
    )
    let mirror_enabled = reported(() => chunk.is_mirror_enabled(), b => {
      b.to_string()
    })
    let spare = reported(() => chunk.is_spare(), b => b.to_string())
    let location = reported(() => chunk.media_location(), quoted)
    println(
      "      Chunk protection | IsMirrorEnabled=\{mirror_enabled} | IsSpare=\{spare}",
    )
    println("      MediaLocation=\{location}")
    println("      Chunk status | \{status_text(chunk.status)}")
    print_interleave(chunk, archive)
  }
  print_collection_status("    Chunk", chunks, archive)
}

///|
async fn main {
  guard @env.args() is [_, path, system_uri] else {
    fail("usage: memory_domains ARCHIVE SYSTEM_URI")
  }
  let archive = @snapshot_archive.load(path, "memory domains")
  let client = @moonredfish.Client::from_inventory(archive.replay_resources())
  let system = client.get(system_uri).system_info()
  println("System \{system.resource.uri}")
  if system.resource.link("MemoryDomains") is None {
    println("  MemoryDomains | no collection declared")
    return
  }
  let domains = system.memory_domains(client)
  for domain in domains.items.value().unwrap_or([]) {
    print_domain(domain, client, archive) catch {
      _ => println("    MemoryChunks | unreadable")
    }
  }
  print_collection_status("  Domain", domains, archive)
}
