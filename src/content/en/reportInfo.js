/* =============================================================================
   ISSEA Time Series Studio — Step 9 ⓘ texts (Report · TS-100) (English)
   -----------------------------------------------------------------------------
   Terminology-accurate translation of src/content/fr/reportInfo.js.
   ========================================================================== */

export const reportInfo = {
  derive: {
    title: 'Why the report recomputes nothing',
    body: `The report is produced from your session's analysis memory: every figure
    it contains was computed at the moment you went through the corresponding step,
    and is restated as is. Nothing is re-estimated for the document.

    This constraint is not a technical one, it is methodological. A report that
    reran the computations could show results different from the ones you saw on
    screen, for example if an estimation involves some randomness, or if an option
    changed in the meantime. The document must be a faithful witness of the
    journey, not a second analysis.

    Direct consequence: a step you did not go through appears as "not covered."
    The report says so rather than filling the gap.`,
  },

  completude: {
    title: 'The three states of a section',
    body: `"Covered": the step was carried out and finalized, the section restates
    everything it established.

    "Partial": the step was started but not completed, or some elements are
    missing: for instance, estimated models whose residual diagnostics were never
    consulted. The section restates what exists and flags what is missing.

    "Not covered": the step was not done. The section simply states that fact. You
    can uncheck it to remove it from the document, but keeping it is more honest:
    a reader will then know that the dynamic analysis was not omitted by an
    oversight in writing, but because it never took place.`,
  },

  limites: {
    title: 'How the "Limitations" section is produced',
    body: `It contains no generic text: each caveat is triggered by a rule that
    reads a precise fact from your journey. A model whose diagnostics reject an
    assumption, a test set never opened, a sample too short relative to the
    periodicity, stationarity assumed rather than established, a model estimated
    after the test set was opened, imputed values, a confirmed break: each of
    these cases produces a paragraph explaining the scope of the caveat.

    A limitation that does not apply to your analysis is not mentioned. If no
    rule triggers, the section says so, and reminds you that these rules only
    detect what is measurable within the journey: they judge neither the
    relevance of the variables chosen nor the quality of the source.

    This is the section that makes a report credible. Work that does not state
    its limitations invites the reader to look for them, and to doubt the rest.`,
  },

  formats: {
    title: 'Which format to choose',
    body: `HTML: recommended. The document is self-contained (charts are embedded
    as vectors, no attached files), opens in any browser with no installation, and
    stays sharp at every zoom level.

    Word: choose this if you need to rework and edit the text, or fold it into a
    thesis. Charts are converted to high-resolution images.

    PDF: fixed layout, identical to the HTML — it is in fact the HTML, printed.
    Preferable for a formal submission or transmission. This format depends on a
    browser installed on the machine; if it is unavailable, it is flagged as such
    and the other two remain open.`,
  },

  decisions: {
    title: 'The decision log',
    body: `The report ends with a timestamped list of the choices you made: the
    transformation kept, the treatment of an outlier, the verdict on a break, the
    model estimated, the ranking metric.

    This is what sets a reproducible report apart from a mere restatement of
    results. Two analysts starting from the same data can, in all rigor, reach
    different conclusions: it is their decisions that explain the gap. Making them
    visible lets a reader discuss them, and lets you defend them.`,
  },
}

export default reportInfo
