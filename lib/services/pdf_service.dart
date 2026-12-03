import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/paper.dart';

/// 试卷 PDF 生成。
///
/// 中文必须**全局套用内嵌字体**（[pw.ThemeData.withFont]），否则会显示为乱码方框。
class PdfService {
  PdfService(this.fontData);

  /// 中文字体（Noto Sans SC，SIL OFL 1.1）的字节数据。
  final ByteData fontData;

  static final PdfColor _primary = PdfColor.fromHex('#2C4F72');
  static final PdfColor _ink = PdfColor.fromHex('#1F2530');
  static final PdfColor _faint = PdfColor.fromHex('#8B93A1');

  Future<Uint8List> build(Paper paper, {bool withAnswers = true}) async {
    final font = pw.Font.ttf(fontData);
    final doc = pw.Document(
      theme: pw.ThemeData.withFont(
        base: font,
        bold: font,
        italic: font,
        boldItalic: font,
      ),
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(40, 44, 40, 44),
        build: (context) => [
          _header(paper),
          pw.SizedBox(height: 16),
          for (var i = 0; i < paper.items.length; i++)
            _questionBlock(i, paper.items[i]),
        ],
        footer: (context) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            '第 ${context.pageNumber} / ${context.pagesCount} 页',
            style: pw.TextStyle(fontSize: 9, color: _faint),
          ),
        ),
      ),
    );

    if (withAnswers && paper.items.isNotEmpty) {
      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.fromLTRB(40, 44, 40, 44),
          build: (context) => [
            pw.Text(
              '参考答案与解析',
              style: pw.TextStyle(
                fontSize: 20,
                fontWeight: pw.FontWeight.bold,
                color: _primary,
              ),
            ),
            pw.SizedBox(height: 6),
            pw.Divider(color: _faint),
            pw.SizedBox(height: 10),
            for (var i = 0; i < paper.items.length; i++)
              _answerBlock(i, paper.items[i]),
          ],
        ),
      );
    }

    return doc.save();
  }

  pw.Widget _header(Paper paper) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          paper.title,
          style: pw.TextStyle(
            fontSize: 20,
            fontWeight: pw.FontWeight.bold,
            color: _ink,
          ),
        ),
        pw.SizedBox(height: 6),
        pw.Text(
          '${paper.source.label} · 共 ${paper.items.length} 题 · '
          '${_date(paper.createdAt)} 生成',
          style: pw.TextStyle(fontSize: 10, color: _faint),
        ),
        pw.SizedBox(height: 8),
        pw.Divider(color: _faint),
      ],
    );
  }

  pw.Widget _questionBlock(int index, PaperItem item) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 14),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            '${index + 1}. ${item.problemText}',
            style: pw.TextStyle(fontSize: 12, height: 1.5, color: _ink),
          ),
          if (item.typeTags.isNotEmpty)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 3),
              child: pw.Text(
                '（${item.typeTags.join('、')}）',
                style: pw.TextStyle(fontSize: 9, color: _faint),
              ),
            ),
        ],
      ),
    );
  }

  pw.Widget _answerBlock(int index, PaperItem item) {
    final solutions =
        item.solutions.where((s) => s.content.trim().isNotEmpty).toList();
    final answer = item.correctAnswer.trim();
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 14),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            '${index + 1}. ${answer.isEmpty ? '（未提供答案）' : answer}',
            style: pw.TextStyle(
              fontSize: 11.5,
              fontWeight: pw.FontWeight.bold,
              color: _ink,
            ),
          ),
          for (final solution in solutions)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 3, left: 10),
              child: pw.Text(
                solution.title.isEmpty
                    ? solution.content
                    : '【${solution.title}】${solution.content}',
                style: pw.TextStyle(fontSize: 10.5, height: 1.5, color: _faint),
              ),
            ),
        ],
      ),
    );
  }

  static String _date(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

  static String _two(int v) => v.toString().padLeft(2, '0');
}
