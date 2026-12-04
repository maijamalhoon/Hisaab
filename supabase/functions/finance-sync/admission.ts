// Identity may be enabled before independent recovery is ready. Public clients
// cannot enable financial authority with a build flag or a request parameter.
export function admission(
  ready: string | undefined,
  owners: string | undefined,
  limit: string | undefined,
  owner: string,
): "ready" | "sync_not_ready" | "pilot_access" {
  if (ready !== "true") return "sync_not_ready";
  if (!["10", "50"].includes(limit ?? "")) return "sync_not_ready";
  try {
    const list = JSON.parse(owners ?? "");
    if (
      !Array.isArray(list) || list.length < 1 || list.length > Number(limit) ||
      new Set(list).size !== list.length || list.some((id) =>
        typeof id !== "string" ||
        !/^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/.test(id)
      )
    ) {
      return "sync_not_ready";
    }
    return list.includes(owner) ? "ready" : "pilot_access";
  } catch {
    return "sync_not_ready";
  }
}
