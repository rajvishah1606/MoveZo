// Turns the fixed Customer app rows of "All Issues" green and marks them DONE.
// Use: open the sheet > Extensions > Apps Script > paste this > Run.
//
// DONE = fixed in the customer app code (29 Nov 2026) and checked by code
// review and automated tests where they exist. Not yet retested on a phone.
function markCustomerRowsDone() {
  const done = [
    // Critical
    'F2', 'T6', 'T7', 'AT-02', 'AT-07', 'AT-13',
    // High
    'A6', 'X2', 'X3', 'F1', 'T5', 'FV-071',
    // Medium
    'T2', 'A5', 'A9', 'A10', 'A22', 'A26', 'X10', 'X12', 'X15', 'E5', 'T11',
    'AT-10', 'FV-078c', 'FV-079', 'RD-02',
    // Low
    'A11', 'A28', 'X13', 'M4', 'F4', 'E6', 'T10', 'FV-058b', 'FV-081b',
    'AD-01',
  ];

  const sheet = SpreadsheetApp.getActiveSpreadsheet().getSheetByName('All Issues');
  const rows = sheet.getDataRange().getValues();
  const header = rows[0];
  const idCol = header.indexOf('ID');
  const statusCol = header.indexOf('Status');
  if (idCol < 0 || statusCol < 0) throw new Error('ID or Status column not found');

  const left = new Set(done);
  for (let r = 1; r < rows.length; r++) {
    const id = String(rows[r][idCol]).trim();
    if (!left.has(id)) continue;
    // The whole row turns green; the Status cell says DONE.
    sheet.getRange(r + 1, 1, 1, header.length).setBackground('#b7e1cd');
    sheet.getRange(r + 1, statusCol + 1)
      .setValue('DONE')
      .setFontColor('#0b5d1e')
      .setFontWeight('bold');
    left.delete(id);
  }
  Logger.log('Marked ' + (done.length - left.size) + ' of ' + done.length);
  if (left.size) Logger.log('Not found: ' + Array.from(left).join(', '));
}
