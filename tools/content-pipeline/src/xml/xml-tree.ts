import { SaxesParser } from 'saxes';

/** A minimal element tree. Text content is kept only to detect stray text. */
export interface XmlElement {
  name: string;
  attributes: Record<string, string>;
  children: XmlElement[];
  /** Concatenated non-whitespace text directly inside this element. */
  text: string;
  line: number;
}

export class XmlSecurityError extends Error {
  constructor(
    readonly code: string,
    message: string,
  ) {
    super(message);
  }
}

/**
 * Parses XML strictly. Rejects any DOCTYPE (and therefore any entity
 * declaration) and processing instructions other than the XML declaration,
 * so the content can never pull in external resources or expand entities.
 */
export function parseXml(source: string, options: { allowPlainDoctype?: boolean } = {}): XmlElement {
  const parser = new SaxesParser({ xmlns: false, position: true });
  const stack: XmlElement[] = [];
  let root: XmlElement | undefined;
  let failure: Error | undefined;

  parser.on('doctype', (doctype) => {
    // An editor's plain public DOCTYPE is harmless when it has no internal
    // subset (no entity declarations); saxes never fetches external DTDs.
    if (options.allowPlainDoctype && !doctype.includes('[')) return;
    failure ??= new XmlSecurityError('xml.doctype', 'DOCTYPE declarations (and entities) are not allowed.');
  });
  parser.on('processinginstruction', (pi) => {
    failure ??= new XmlSecurityError('xml.processing_instruction', `Processing instruction <?${pi.target}?> is not allowed.`);
  });
  parser.on('opentag', (tag) => {
    const attributes: Record<string, string> = {};
    // With xmlns disabled, saxes reports attribute values as plain strings.
    for (const [key, value] of Object.entries(tag.attributes)) attributes[key] = String(value);
    const element: XmlElement = { name: tag.name, attributes, children: [], text: '', line: parser.line };
    const parent = stack[stack.length - 1];
    if (parent) parent.children.push(element);
    else root = element;
    stack.push(element);
  });
  parser.on('closetag', () => {
    stack.pop();
  });
  parser.on('text', (text) => {
    const parent = stack[stack.length - 1];
    if (parent && text.trim() !== '') parent.text += text.trim();
  });
  parser.on('cdata', (text) => {
    const parent = stack[stack.length - 1];
    if (parent && text.trim() !== '') parent.text += text.trim();
  });
  parser.on('error', (err) => {
    failure ??= err;
  });

  try {
    parser.write(source).close();
  } catch (err) {
    failure ??= err as Error;
  }
  if (failure) throw failure;
  if (!root) throw new Error('Document has no root element.');
  return root;
}
