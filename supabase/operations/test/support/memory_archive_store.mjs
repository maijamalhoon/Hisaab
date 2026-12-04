export class MemoryStore {
  objects = new Map();
  revision = 0;
  versioned = false;
  noDelete = false;
  async assertUnversioned() {
    if (this.versioned) throw Error("versioned");
  }
  async assertSafeStorage() {
    await this.assertUnversioned();
  }
  async get(k) {
    return this.objects.get(k) ?? null;
  }
  async head(k) {
    const item = this.objects.get(k);
    return item ? { etag: item.etag, bytes: item.bytes.length } : null;
  }
  async put(k, bytes, { absent, etag }) {
    const old = this.objects.get(k);
    if (absent ? !!old : old?.etag !== etag) {
      const error = Error("PreconditionFailed");
      error.name = "PreconditionFailed";
      throw error;
    }
    this.objects.set(k, {
      bytes: Buffer.from(bytes),
      etag: `"${++this.revision}"`,
    });
  }
  async *list(prefix) {
    for (const key of this.objects.keys()) {
      if (key.startsWith(prefix)) yield { key };
    }
  }
  async remove(k) {
    if (!this.noDelete) this.objects.delete(k);
  }
  close() {}
}
