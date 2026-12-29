import { describe, expect, it, vi } from 'vitest';
import {
  buildArchiveDescription,
  buildArchiveDisplayName,
  buildArchiveFolderParts,
  buildMultipartRelatedBody,
  detectArchiveFormat,
  detectImageMimeFromBytes,
  downloadPdfFromGDrive,
  hasOriginalFileSignature,
  hasPdfSignature,
  isPdfFileName,
  isSupportedArchiveFileName,
  prepareGDriveUploadTarget,
  readGDriveConfig,
  sanitizeArchiveError,
  sanitizeArchiveFileName,
  sha256Hex,
  uploadOriginalToGDrive,
  uploadPdfToGDrive,
} from '../../../supabase/functions/_shared/pdfArchive';

describe('pdfArchive shared helpers', () => {
  it('validates all supported original formats and file signatures', () => {
    expect(isPdfFileName('drawing.PDF')).toBe(true);
    expect(isPdfFileName('drawing.dwg')).toBe(false);
    expect(isSupportedArchiveFileName('drawing.PDF')).toBe(true);
    expect(isSupportedArchiveFileName('photo.jpeg')).toBe(true);
    expect(isSupportedArchiveFileName('photo.png')).toBe(true);
    expect(isSupportedArchiveFileName('cad.dwg')).toBe(true);
    expect(isSupportedArchiveFileName('cad.dxf')).toBe(true);
    expect(isSupportedArchiveFileName('readme.txt')).toBe(false);

    expect(detectArchiveFormat('photo.JPEG')).toEqual({ ext: '.jpg', mimeType: 'image/jpeg' });
    expect(detectArchiveFormat('cad.dwg')).toEqual({ ext: '.dwg', mimeType: 'application/acad' });
    expect(detectArchiveFormat('cad.dxf')).toEqual({ ext: '.dxf', mimeType: 'application/dxf' });

    expect(hasPdfSignature(new TextEncoder().encode('%PDF-1.7\nhello'))).toBe(true);
    expect(hasPdfSignature(new TextEncoder().encode('PK\x03\x04zip'))).toBe(false);
    expect(hasOriginalFileSignature('a.png', new Uint8Array([137, 80, 78, 71, 13, 10, 26, 10, 0]))).toBe(true);
    expect(hasOriginalFileSignature('a.jpg', new Uint8Array([255, 216, 255, 224]))).toBe(true);
    expect(hasOriginalFileSignature('a.dwg', new TextEncoder().encode('AC1032'))).toBe(true);
    expect(hasOriginalFileSignature('a.dxf', new TextEncoder().encode('0\nSECTION\n'))).toBe(true);
    expect(hasOriginalFileSignature('a.png', new TextEncoder().encode('not-a-png'))).toBe(false);

    // PDF with leading UTF-8 BOM / whitespace within first 1024 bytes (ISO 32000)
    const bomPdf = new Uint8Array([0xef, 0xbb, 0xbf, 0x20, 0x0a, ...new TextEncoder().encode('%PDF-1.7\nbody')]);
    expect(hasPdfSignature(bomPdf)).toBe(true);
    expect(hasOriginalFileSignature('bom.pdf', bomPdf)).toBe(true);
    const tooLatePdf = new Uint8Array(1050);
    tooLatePdf.fill(0x20);
    tooLatePdf.set(new TextEncoder().encode('%PDF-1.7'), 1030);
    expect(hasPdfSignature(tooLatePdf)).toBe(false);

    // Mismatched image extension (PNG bytes named .jpg)
    const pngBytes = new Uint8Array([137, 80, 78, 71, 13, 10, 26, 10, 0]);
    const jpgBytes = new Uint8Array([255, 216, 255, 224, 0, 16]);
    expect(detectImageMimeFromBytes(pngBytes)).toBe('image/png');
    expect(detectImageMimeFromBytes(jpgBytes)).toBe('image/jpeg');
    expect(detectImageMimeFromBytes(new TextEncoder().encode('hello'))).toBeNull();
    expect(hasOriginalFileSignature('wechat.jpg', pngBytes)).toBe(true);
    expect(hasOriginalFileSignature('camera.png', jpgBytes)).toBe(true);
  });

  it('sanitizes names preserving original extensions and partitions folders using Asia/Shanghai date', () => {
    expect(sanitizeArchiveFileName('a/b\\图:纸?.pdf')).toBe('图_纸_.pdf');
    expect(sanitizeArchiveFileName('a/b\\照片?.jpeg')).toBe('照片_.jpeg');
    expect(sanitizeArchiveFileName('noext')).toBe('noext.bin');
    const longPng = `${'x'.repeat(150)}.png`;
    const sanitizedLong = sanitizeArchiveFileName(longPng);
    expect(sanitizedLong.endsWith('.png')).toBe(true);
    expect(sanitizedLong.length).toBeLessThanOrEqual(120);

    // 2026-12-31T20:00:00Z is 2027-01-01 04:00 in Asia/Shanghai
    expect(buildArchiveFolderParts('2026-12-31T20:00:00Z')).toEqual(['2027', '01']);
    expect(
      buildArchiveDisplayName('2026-12-31T20:00:00Z', 'RFQ-1234', '线束图.dwg', 'a'.repeat(64)),
    ).toBe('20270101_RFQ-1234_线束图.dwg');
    expect(
      buildArchiveDisplayName('2026-12-29T05:43:24Z', '6252141200476', '6252141200476+X1纽扣电池转接线.pdf', 'a'.repeat(64)),
    ).toBe('20261229_6252141200476+X1纽扣电池转接线.pdf');
    expect(
      buildArchiveDisplayName('2026-12-25T06:17:47Z', 'LINE-3T-4-CNTLY-V101-GB27', 'LINE-3T-4-CNTLY-V101-GB27.pdf', 'a'.repeat(64)),
    ).toBe('20261225_LINE-3T-4-CNTLY-V101-GB27.pdf');
    expect(
      buildArchiveDisplayName('2026-12-25T06:17:44Z', '6252141200498 右前边GMSL线', '6252141200498 右前边GMSL线.pdf', 'a'.repeat(64)),
    ).toBe('20261225_6252141200498 右前边GMSL线.pdf');
    expect(
      buildArchiveDisplayName('2026-12-29T05:43:24Z', 'M12', 'M1200-cable.pdf', 'a'.repeat(64)),
    ).toBe('20261229_M12_M1200-cable.pdf');
    const longDisplay = buildArchiveDisplayName('2026-12-31T20:00:00Z', 'RFQ-1234', `${'线'.repeat(150)}.jpeg`, 'a'.repeat(64));
    expect(longDisplay.endsWith('.jpeg')).toBe(true);
    expect(longDisplay.length).toBeLessThanOrEqual(150);
  });

  it('reads config safely and redacts OAuth tokens from error messages', () => {
    expect(readGDriveConfig(() => undefined)).toBeNull();
    expect(readGDriveConfig((k) => ({ GDRIVE_CLIENT_ID: 'id', GDRIVE_CLIENT_SECRET: 'sec', GDRIVE_REFRESH_TOKEN: 'rt' })[k])).toEqual({
      clientId: 'id',
      clientSecret: 'sec',
      refreshToken: 'rt',
      rootFolderId: undefined,
    });
    expect(sanitizeArchiveError(new Error('fail ya29.abc-123 and 1//xyz-999'))).toBe('fail [redacted] and [redacted]');
  });

  it('builds traceability description and multipart body preserving binary bytes', () => {
    const desc = buildArchiveDescription({
      source: 'quote_request',
      refId: 'req-1',
      refCode: 'RFQ-001',
      fileIndex: 0,
      originalName: 'demo.png',
      mimeType: 'image/png',
      sha256: 'b'.repeat(64),
      sizeBytes: 12,
      uploaderName: '张三',
      uploaderCompany: '测试公司',
      uploaderPhone: '13800000000',
      uploaderRole: 'visitor',
      submittedAt: '2026-12-23T07:00:00.000Z',
    });
    expect(desc).toContain('ref_code=RFQ-001');
    expect(desc).toContain('mime_type=image/png');
    expect(desc).toContain('uploader=张三 | 测试公司 | 13800000000');

    const payload = new Uint8Array([37, 80, 68, 70, 45, 49, 46, 52]);
    const multipart = buildMultipartRelatedBody({ name: 'test.pdf' }, payload, 'application/pdf', 'test_boundary');
    const text = new TextDecoder().decode(multipart.body);
    expect(multipart.contentType).toBe('multipart/related; boundary=test_boundary');
    expect(text).toContain('"name":"test.pdf"');
    expect(text).toContain('%PDF-1.4');
  });

  it('uploads with real mimeType, reuses precomputedTarget so OAuth token is fetched once, and downloads', async () => {
    const calls: string[] = [];
    let tokenCalls = 0;
    const uploadBodies: string[] = [];
    const pdfBytes = new TextEncoder().encode('%PDF-1.4 test');
    const pngBytes = new Uint8Array([137, 80, 78, 71, 13, 10, 26, 10, 1]);
    const pdfDigest = await sha256Hex(pdfBytes);
    const pngDigest = await sha256Hex(pngBytes);

    const mockFetch = vi.fn<typeof fetch>(async (input, init) => {
      const url = String(input);
      calls.push(`${init?.method ?? 'GET'} ${url}`);
      if (url.includes('oauth2.googleapis.com/token')) {
        tokenCalls += 1;
        return new Response(JSON.stringify({ access_token: 'mock-access' }), { status: 200 });
      }
      if (url.includes('/drive/v3/files?') && (!init?.method || init.method === 'GET')) {
        expect(url).toContain('orderBy=createdTime');
        return new Response(JSON.stringify({ files: [] }), { status: 200 });
      }
      if (url === 'https://www.googleapis.com/drive/v3/files' && init?.method === 'POST') {
        const body = JSON.parse(String(init.body)) as { name: string };
        return new Response(JSON.stringify({ id: `folder-${body.name}` }), { status: 200 });
      }
      if (url.includes('/upload/drive/v3/files')) {
        const bodyBytes = init?.body as Uint8Array;
        uploadBodies.push(new TextDecoder().decode(bodyBytes));
        return new Response(JSON.stringify({ id: `file-${uploadBodies.length}`, name: `uploaded-${uploadBodies.length}` }), { status: 200 });
      }
      if (url.includes('/drive/v3/files/file-1?alt=media')) {
        return new Response(pdfBytes, { status: 200 });
      }
      return new Response('unexpected', { status: 500 });
    });

    const config = { clientId: 'cid', clientSecret: 'csec', refreshToken: 'rt' };
    const target = await prepareGDriveUploadTarget(mockFetch, config, '2026-12-23T07:00:00.000Z');
    const first = await uploadPdfToGDrive(mockFetch, config, {
      source: 'quote_request',
      refId: 'req-1',
      refCode: 'RFQ-1',
      fileIndex: 0,
      originalName: 'demo.pdf',
      mimeType: 'application/pdf',
      sha256: pdfDigest,
      sizeBytes: pdfBytes.length,
      uploaderName: '李四',
      uploaderRole: 'visitor',
      submittedAt: '2026-12-23T07:00:00.000Z',
    }, pdfBytes, target);
    const second = await uploadOriginalToGDrive(mockFetch, config, {
      source: 'quote_request',
      refId: 'req-1',
      refCode: 'RFQ-1',
      fileIndex: 1,
      originalName: 'photo.png',
      mimeType: 'image/png',
      sha256: pngDigest,
      sizeBytes: pngBytes.length,
      uploaderName: '李四',
      uploaderRole: 'visitor',
      submittedAt: '2026-12-23T07:00:00.000Z',
    }, pngBytes, target);

    expect(tokenCalls).toBe(1);
    expect(uploadBodies[0]).toContain('Content-Type: application/pdf');
    expect(uploadBodies[1]).toContain('Content-Type: image/png');
    expect(first.folderPath).toBe('wire-harness-pdf-archive/2026/12');
    expect(second.externalPath).toBe('wire-harness-pdf-archive/2026/12/20261223_RFQ-1_photo.png');
    expect(calls.some((line) => line.startsWith('POST https://www.googleapis.com/upload/drive/v3/files'))).toBe(true);

    const downloaded = await downloadPdfFromGDrive(mockFetch, config, 'file-1');
    expect(Array.from(downloaded)).toEqual(Array.from(pdfBytes));
    expect(tokenCalls).toBe(2);
  });
});
