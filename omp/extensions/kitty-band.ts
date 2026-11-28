// omp 19.x ComposerShape contract (flat object; 18.x used a nested `style`).
// NOTE: in omp 19.2.1 the interactive renderer resolves shapes from a builtin-only
// registry — a shape registered here never reaches the composer (verified: even
// overriding the builtin "box"/"band" entry is ignored by the TUI). Kept so the
// shape comes back if/when that wiring is fixed; until then composer.shape must
// name a builtin.
interface ComposerTopCtx {
  width: number;
  status?: { content: string; width: number };
}

interface ComposerRowCtx {
  gutter: string;
  text: string;
  pad: string;
  first: boolean;
  last: boolean;
  border(text: string): string;
}

interface ComposerShapeApi {
  registerComposerShape(def: {
    id: string;
    label: string;
    description?: string;
    statusAttachment?: string;
    bottomBar?: string;
    bottomBarGap?: boolean;
    sideBorders?: boolean;
    gutter?: string;
    paddingX?: number;
    sideWidth(paddingX: number): number;
    top?(ctx: ComposerTopCtx): string;
    row(ctx: ComposerRowCtx): string[];
  }): void;
}

export default function (pi: ComposerShapeApi) {
  pi.registerComposerShape({
    id: "user.kitty-band",
    label: "Kitty Band",
    description: "Status band with a dash-arrow prompt and no side chrome",
    statusAttachment: "top-band",
    bottomBar: "none",
    bottomBarGap: false,
    sideBorders: false,
    gutter: "╰─❯ ",
    paddingX: 0,
    sideWidth: () => 0,
    // statusAttachment "top-band" hands the drawn status row over via ctx.status;
    // without top() it is never emitted and the status line vanishes.
    top({ status, width }) {
      if (!status?.content) return "";
      return status.width > width ? status.content.slice(0, width) : status.content;
    },
    row({ gutter, text, pad, border }) {
      return [(gutter ? border(gutter) : "") + text + pad];
    },
  });
}
