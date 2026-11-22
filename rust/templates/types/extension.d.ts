/**
 * The contract between the app and an extension script.
 *
 * Use it together with `kyounime.d.ts` (the `Http` and `Document` globals).
 * An extension is an ES module that exports an object (`export default`) or
 * named functions, one for each capability listed in its `manifest.json`:
 *
 * ```ts
 * export default {
 *   async search({ query, page }) { ... },
 * } satisfies Kyounime.Extension;
 * ```
 *
 * The host validates everything you return. A missing required field (for
 * example an item without a `title`) makes the call fail with an
 * "invalid result" error instead of showing broken data in the app.
 * Unknown extra fields are ignored. `undefined` fields may simply be left out,
 * and `null` is accepted wherever a value is optional.
 */
declare namespace Kyounime {
  type Awaitable<T> = T | Promise<T>;

  /** Numeric ids are accepted and converted to strings by the host. */
  type Id = string | number;

  /** One page of a listing. Page numbers start at 1. */
  interface Page<T> {
    items: T[];
    /** Whether a following page exists. Defaults to `false`. */
    has_next?: boolean;
  }

  /** A title in a listing (ongoing, trending, search results). */
  interface MediaSummary {
    id: Id;
    title: string;
    /** Cover image URL. */
    cover?: string | null;
    /** The page on the original website. */
    url?: string | null;
  }

  interface MediaDetails {
    id: Id;
    title: string;
    cover?: string | null;
    description?: string | null;
    /** Free text such as "Ongoing" or "Completed"; sites do not agree. */
    status?: string | null;
    genres?: string[];
    url?: string | null;
  }

  /** An anime episode or a manga chapter. */
  interface Episode {
    id: Id;
    title?: string | null;
    /** Useful for sorting; may be fractional (for example 10.5). */
    number?: number | null;
    /** As shown by the site; no format is enforced. */
    date?: string | null;
  }

  /** A playable stream (anime) or a page image (manga). */
  interface MediaSource {
    url: string;
    /** For example "720p" or "Server 2". */
    label?: string | null;
    /** Headers the player must send, such as `referer`. */
    headers?: Record<string, string>;
  }

  // -- Arguments the host passes to each capability ---------------------------

  interface PageArgs {
    /** Starts at 1. */
    page: number;
  }

  interface SearchArgs extends PageArgs {
    query: string;
  }

  /** For `details` and `episodes`: the `id` of a `MediaSummary`. */
  interface MediaArgs {
    id: string;
  }

  interface SourcesArgs {
    /** The `id` of the `MediaSummary` the episode belongs to. */
    media_id: string;
    /** The `id` of the `Episode`. */
    episode_id: string;
  }

  /**
   * What an extension exports. Implement exactly the capabilities declared
   * in `manifest.json`: declaring one that is not exported fails the install,
   * and an exported function that is not declared is never called.
   *
   * Every function may be `async`. Throwing (or rejecting) reports an error
   * to the user; the message is shown, so make it meaningful, for example
   * `throw new Error("Site layout changed")`.
   *
   * Each call must finish in 30 seconds (JavaScript that never yields is
   * interrupted sooner) and may return at most 8 MiB of JSON.
   */
  interface Extension {
    /** Currently airing anime / recently updated manga. */
    ongoing?(args: PageArgs): Awaitable<Page<MediaSummary>>;
    trending?(args: PageArgs): Awaitable<Page<MediaSummary>>;
    search?(args: SearchArgs): Awaitable<Page<MediaSummary>>;
    details?(args: MediaArgs): Awaitable<MediaDetails>;
    /** Episodes (anime) or chapters (manga) of one title. */
    episodes?(args: MediaArgs): Awaitable<Episode[]>;
    /** Streams (anime) or page images (manga) of one episode. */
    sources?(args: SourcesArgs): Awaitable<MediaSource[]>;
  }
}
