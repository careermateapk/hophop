// Minimal Cloudflare types so the server needs no npm packages.
interface D1Result<T = unknown> { results: T[]; success: boolean; meta: { changes?: number; last_row_id?: number } }
interface D1PreparedStatement {
  bind(...values: unknown[]): D1PreparedStatement;
  first<T = Record<string, unknown>>(col?: string): Promise<T | null>;
  all<T = Record<string, unknown>>(): Promise<D1Result<T>>;
  run(): Promise<D1Result>;
}
interface D1Database {
  prepare(sql: string): D1PreparedStatement;
  batch(stmts: D1PreparedStatement[]): Promise<D1Result[]>;
}
interface ExecutionContext { waitUntil(p: Promise<unknown>): void }
