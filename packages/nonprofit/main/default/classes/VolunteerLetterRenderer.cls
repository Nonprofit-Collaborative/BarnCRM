/**
 * Turns a merged letter into a PDF through Core's renderer (`DocumentTemplates.renderPdf`), the
 * one every merged document uses.
 *
 * Virtual so a bulk test can stand in a renderer that skips the PDF service and measures only
 * the generator's own queries and saves.
 */
public with sharing virtual class VolunteerLetterRenderer {
	public virtual Blob render(String html) {
		return DocumentTemplates.renderPdf(html);
	}
}
