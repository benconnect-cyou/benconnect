import 'data.dart';
import 'site.dart';

String loginPage(
  bool en, {
  bool invalid = false,
  bool signedOut = false,
  String? next,
}) =>
    '''
<div class="stack narrow">
  <h1>${en ? 'Sign in' : 'Anmelden'}</h1>
  <p>${en ? 'Sign in with your verified email address.' : 'Melde dich mit deiner bestätigten E-Mail-Adresse an.'}</p>
  ${signedOut ? '<p role="status">${en ? 'You have signed out.' : 'Du bist abgemeldet.'}</p>' : ''}
  ${invalid ? '<p class="error" role="alert">${en ? 'Check your details and try again.' : 'Prüfe deine Angaben und versuche es erneut.'}</p>' : ''}
  <form method="post" action="/login" class="card stack">
    ${next == null ? '' : '<input type="hidden" name="next" value="${escape(next)}">'}
    <label>${en ? 'Email address' : 'E-Mail-Adresse'}<input type="email" name="email" autocomplete="email" maxlength="254" required></label>
    <label>${en ? 'Password' : 'Passwort'}<input type="password" name="password" autocomplete="current-password" maxlength="128" required></label>
    <button>${en ? 'Sign in' : 'Anmelden'}</button>
    <div class="cluster"><a href="/forgot-password">${en ? 'Forgot your password?' : 'Passwort vergessen?'}</a><a href="/register">${en ? 'Create an account' : 'Konto erstellen'}</a></div>
  </form>
</div>''';

String logoutPage(bool en) =>
    '''
<div class="stack narrow">
  <h1>${en ? 'Sign out' : 'Abmelden'}</h1>
  <p>${en ? 'Do you want to end your session on this device?' : 'Möchtest du deine Sitzung auf diesem Gerät beenden?'}</p>
  <form method="post" action="/logout" class="card stack">
    <button type="submit">${en ? 'Sign out' : 'Abmelden'}</button>
    <a href="/dashboard">${en ? 'Back to dashboard' : 'Zurück zum Dashboard'}</a>
  </form>
</div>''';

String registerPage(
  bool en, {
  bool enabled = false,
  String? pendingEmail,
  String? result,
}) {
  if (!enabled)
    return '''<div class="stack narrow"><h1>${en ? 'Create an account' : 'Konto erstellen'}</h1>
    <p>${en ? 'Registration is currently closed.' : 'Die Registrierung ist derzeit geschlossen.'} <a href="/login">${en ? 'Sign in' : 'Zur Anmeldung'}</a></p></div>''';
  return '''<div class="stack narrow"><h1>${en ? 'Create an account' : 'Konto erstellen'}</h1>
    <p>${en ? 'You will receive a six-digit code by email.' : 'Du erhältst einen sechsstelligen Code per E-Mail.'}</p>
    ${result == 'invalid' ? '<p role="alert">${en ? 'Check your details and try again.' : 'Prüfe deine Angaben und versuche es erneut.'}</p>' : ''}
    ${result == 'sent' ? '<p role="status">${en ? 'If this address can be verified, you will receive a code by email.' : 'Wenn die Adresse bestätigt werden kann, erhältst du einen Code per E-Mail.'}</p>' : ''}
    ${pendingEmail == null ? '''<form method="post" action="/register/start" class="card stack">
      <label>${en ? 'Display name' : 'Anzeigename'}<input name="name" minlength="2" maxlength="60" autocomplete="nickname" required></label>
      <label>${en ? 'Email address' : 'E-Mail-Adresse'}<input name="email" type="email" autocomplete="email" required></label>
      <button>${en ? 'Send code' : 'Code senden'}</button><a href="/login">${en ? 'Sign in' : 'Zur Anmeldung'}</a>
    </form>''' : '''<form method="post" action="/register/verify" class="card stack">
      <p class="break">${en ? 'Code for ' : 'Code für '}${escape(pendingEmail)}</p>
      <label>${en ? 'Email code' : 'E-Mail-Code'}<input name="otp" inputmode="numeric" pattern="[0-9]{6}" autocomplete="one-time-code" required></label>
      <label>${en ? 'New password' : 'Neues Passwort'}<input name="password" type="password" minlength="12" maxlength="128" autocomplete="new-password" required></label>
      <button>${en ? 'Verify account' : 'Konto bestätigen'}</button>
    </form><a href="/register?reset=1">${en ? 'Use a different email address' : 'Andere E-Mail-Adresse'}</a>'''}
  </div>''';
}

String forgotPasswordPage(bool en, {String? result}) =>
    '''<div class="stack narrow">
  <h1>${en ? 'Reset your password' : 'Passwort zurücksetzen'}</h1>
  <p>${en ? 'Request a link to set a new password.' : 'Fordere einen Link für ein neues Passwort an.'}</p>
  ${result == 'sent' ? '<p role="status">${en ? 'If an account exists, you will receive an email.' : 'Wenn ein passendes Konto existiert, erhältst du eine E-Mail.'}</p>' : ''}
  ${result == 'invalid' ? '<p role="alert">${en ? 'The link is missing or has expired. Request a new link.' : 'Der Link fehlt oder ist abgelaufen. Fordere einen neuen Link an.'}</p>' : ''}
  <form method="post" action="/forgot-password" class="card stack">
    <label>${en ? 'Email address' : 'E-Mail-Adresse'}<input name="email" type="email" autocomplete="email" required></label>
    <button>${en ? 'Request a link' : 'Link anfordern'}</button>
  </form>
</div>''';

String resetPasswordPage(bool en, String? email, String? token) {
  if (email == null || token == null)
    return '''<div class="stack narrow"><h1>${en ? 'Set a new password' : 'Neues Passwort festlegen'}</h1>
    <p>${en ? 'The link is missing or has expired.' : 'Der Link fehlt oder ist abgelaufen.'} <a href="/forgot-password">${en ? 'Request a new link' : 'Neuen Link anfordern'}</a></p></div>''';
  return '''<div class="stack narrow"><h1>${en ? 'Set a new password' : 'Neues Passwort festlegen'}</h1>
    <p>${en ? 'Use at least twelve characters.' : 'Verwende mindestens zwölf Zeichen.'}</p>
    <form method="post" action="/reset-password" class="card stack">
      <input type="hidden" name="email" value="${escape(email)}"><input type="hidden" name="token" value="${escape(token)}">
      <label>${en ? 'New password' : 'Neues Passwort'}<input name="password" type="password" minlength="12" maxlength="128" autocomplete="new-password" required></label>
      <button>${en ? 'Save password' : 'Passwort speichern'}</button>
    </form>
  </div>''';
}

String sessionAgent(Object? value, bool en) {
  if (value is! String || value.isEmpty)
    return en ? 'Unknown browser' : 'Unbekannter Browser';
  return value.length > 180 ? value.substring(0, 180) : value;
}

String dashboardPage(
  UserAccount user,
  List<Map<String, dynamic>> groups,
  List<Map<String, dynamic>> bookings,
  bool en,
) {
  final groupItems = groups.isEmpty
      ? '<p>${en ? 'You have not joined any study groups yet.' : 'Du bist noch keiner Lerngruppe beigetreten.'}</p>'
      : '<ul>${groups.map((group) => '<li>${escape(group['name'] as String)}</li>').join()}</ul>';
  final bookingItems = bookings.isEmpty
      ? '<p>${en ? 'You have no upcoming bookings.' : 'Du hast keine anstehenden Reservierungen.'}</p>'
      : '<ul>${bookings.map((booking) => '<li>${escape(booking['startLocal'] as String)} · ${escape(booking['roomName'] as String)}</li>').join()}</ul>';
  return '''<div class="stack dashboard-home">
    <header class="dashboard-hero">
      <p class="dashboard-kicker">${en ? 'Overview' : 'Übersicht'}</p>
      <h1 class="break">${en ? 'Hello' : 'Hallo'}, ${escape(user.name)}</h1>
      <p class="dashboard-intro">${en ? 'Your study groups and upcoming bookings at a glance.' : 'Deine Lerngruppen und anstehenden Reservierungen auf einen Blick.'}</p>
      ${user.isAdmin ? '<a href="/admin" class="button secondary dashboard-shortcut">${en ? 'Open administration' : 'Verwaltung öffnen'}</a>' : ''}
    </header>
    <div class="grid dashboard-grid">
      <section class="card dashboard-card stack"><h2>${en ? 'My study groups' : 'Meine Lerngruppen'}</h2>$groupItems<a class="button dashboard-shortcut" href="/dashboard/groups">${en ? 'Browse study groups' : 'Lerngruppen ansehen'}</a></section>
      <section class="card dashboard-card stack"><h2>${en ? 'Upcoming bookings' : 'Anstehende Reservierungen'}</h2>$bookingItems<a class="button dashboard-shortcut" href="/dashboard/bookings">${en ? 'View my bookings' : 'Meine Buchungen ansehen'}</a></section>
    </div>
  </div>''';
}

String settingsPage(
  UserAccount user,
  String? currentSessionId,
  List<Map<String, dynamic>> sessions,
  bool en, {
  String? result,
}) =>
    '''
<div class="stack"><h1>${en ? 'Settings' : 'Einstellungen'}</h1>
  <section class="card stack"><h2>${en ? 'Your data' : 'Deine Daten'}</h2>
    <p>${en ? 'Download your account data as a JSON file: profile, sessions, study groups and room bookings. Passwords and session tokens are not included.' : 'Lade deine Kontodaten als JSON-Datei herunter: Profil, Sitzungen, Lerngruppen und Raumbuchungen. Passwörter und Sitzungs-Token sind nicht enthalten.'}</p>
    <a class="button secondary dashboard-shortcut" href="/dashboard/settings/export">${en ? 'Download data export' : 'Datenexport herunterladen'}</a>
  </section>
  <section class="card stack"><h2>${en ? 'Delete account' : 'Konto löschen'}</h2>
    <p>${en ? 'Your name and email address are replaced, your sign-in ends and your group and class memberships are removed. Content you wrote (messages, submissions, applications) stays and is shown as “Deleted account”. This cannot be undone.' : 'Dein Name und deine E-Mail-Adresse werden durch Platzhalter ersetzt, die Anmeldung endet und Gruppen- sowie Klassenmitgliedschaften werden entfernt. Von dir verfasste Inhalte (Nachrichten, Abgaben, Anträge) bleiben erhalten und erscheinen als „Gelöschtes Konto“. Das kann nicht rückgängig gemacht werden.'}</p>
    <form method="post" action="/dashboard/settings/anonymize" class="stack">
      <label>${en ? 'Confirm with your password' : 'Mit Passwort bestätigen'}<input type="password" name="password" autocomplete="current-password" maxlength="128" required></label>
      <button class="danger">${en ? 'Anonymize my account' : 'Konto anonymisieren'}</button>
    </form>
  </section>
  ${result == null ? '' : '<p role="status">${result == 'saved' ? (en ? 'Changes saved.' : 'Änderungen gespeichert.') : (result == 'teaching'
                    ? (en ? 'You still lead a class. Hand it over before deleting your account.' : 'Du leitest noch eine Klasse. Übergib sie vor der Anonymisierung.')
                    : result == 'last_admin'
                    ? (en ? 'You are the last administrator. Appoint a successor first.' : 'Du bist die letzte Verwaltung. Benenne vorher eine Nachfolge.')
                    : (en ? 'Check your details.' : 'Prüfe deine Angaben.'))}</p>'}
  <section class="card stack"><h2>${en ? 'Profile' : 'Profil'}</h2>
    <form method="post" action="/dashboard/settings/name" class="stack">
      <label>${en ? 'Display name' : 'Anzeigename'}<input name="name" value="${escape(user.name)}" minlength="2" maxlength="100" required></label>
      <button>${en ? 'Save display name' : 'Namensänderung speichern'}</button>
    </form>
  </section>
  <form method="post" action="/dashboard/settings/password" class="card stack">
    <h2>${en ? 'Change password' : 'Passwort ändern'}</h2>
    <label>${en ? 'Current password' : 'Aktuelles Passwort'}<input name="current" type="password" autocomplete="current-password" maxlength="128" required></label>
    <label>${en ? 'New password' : 'Neues Passwort'}<input name="next" type="password" autocomplete="new-password" minlength="12" maxlength="128" required></label>
    <button>${en ? 'Save new password' : 'Neues Passwort speichern'}</button>
  </form>
  <section class="stack"><h2>${en ? 'Active sessions' : 'Aktive Sitzungen'}</h2>
    ${sessions.map((session) => '''<article class="card stack break">
      <p>${escape(sessionAgent(session['userAgent'], en))} · ${en ? 'Since' : 'Seit'} ${escape(session['createdLocal'] as String)}</p>
      ${session['id'] == currentSessionId ? '<p>${en ? 'Current session' : 'Aktuelle Sitzung'}</p>' : '''<form method="post" action="/dashboard/settings/revoke"><input type="hidden" name="id" value="${escape(session['id'] as String)}"><button class="secondary">${en ? 'Sign out this device' : 'Gerät abmelden'}</button></form>'''}
    </article>''').join()}
  </section>
</div>''';

String schoolsPage(List<Map<String, dynamic>> schools, bool en) =>
    '''
<div class="stack"><h1>${en ? 'My schools' : 'Meine Schulen'}</h1>
  <div><a class="button secondary" href="/dashboard/schools/apply">${en ? 'Apply for a school workspace' : 'Schule beantragen'}</a></div>
  ${schools.isEmpty ? '<p>${en ? 'Your account is not associated with a school yet.' : 'Dein Konto ist noch keiner Schule zugeordnet.'}</p>' : ''}
  ${schools.map((school) => '''<article class="card stack"><h2><a href="/dashboard/schools/${escape(school['id'] as String)}">${escape(school['name'] as String)}</a></h2>
    <p>${school['role'] == 'ADMIN'
        ? (en ? 'School administrator' : 'Schuladministration')
        : school['role'] == 'TEACHER'
        ? (en ? 'Teacher' : 'Lehrkraft')
        : (en ? 'Member' : 'Mitglied')}</p>
  </article>''').join()}
</div>''';

String schoolDetailPage(
  Map<String, dynamic> school,
  List<Map<String, dynamic>> groups,
  List<Map<String, dynamic>> members,
  bool en, {
  String? result,
}) {
  final schoolId = school['id'] as String;
  final admin = school['role'] == 'ADMIN';
  final feedback = <String, String>{
    'saved': en ? 'Changes saved.' : 'Änderung gespeichert.',
    'invalid': en ? 'Check the details you entered.' : 'Prüfe die Eingaben.',
    'missing': en
        ? 'This entry is unavailable.'
        : 'Dieser Eintrag ist nicht verfügbar.',
    'account': en
        ? 'There is no verified account for this email address.'
        : 'Für diese Adresse ist kein verifiziertes Konto verfügbar.',
    'full': en
        ? 'This study group is full.'
        : 'Diese Lerngruppe ist bereits voll.',
    'teacherHasClasses': en
        ? 'Transfer the classes to another teacher first.'
        : 'Übertrage die Klassen zuerst an eine andere Lehrkraft.',
    'capacity': en
        ? 'Capacity cannot be lower than current membership.'
        : 'Die Kapazität liegt unter der Mitgliederzahl.',
  };
  return '''<div class="stack"><a href="/dashboard/schools">${en ? 'My schools' : 'Meine Schulen'}</a>
    <h1>${escape(school['name'] as String)}</h1>
    <a href="/dashboard/schools/$schoolId/classes">${en ? 'Open classes' : 'Klassen öffnen'}</a>
    ${feedback[result] == null ? '' : '<p role="status">${feedback[result]}</p>'}
    ${admin ? '''<section class="card stack"><h2>${en ? 'Manage school' : 'Schule verwalten'}</h2>
      <form method="post" action="/dashboard/schools/manage" class="stack"><input type="hidden" name="schoolId" value="$schoolId">
        <label>${en ? 'School name' : 'Schulname'}<input name="name" value="${escape(school['name'] as String)}" minlength="2" maxlength="120" required></label>
        <button name="intent" value="rename">${en ? 'Save school name' : 'Schulname speichern'}</button>
      </form>
      <h2>${en ? 'Members' : 'Mitglieder'}</h2>
      ${members.map((member) => '''<div><p>${escape(member['name'] as String)} · ${escape(member['role'] as String)}</p>
        ${member['role'] == 'ADMIN' ? '' : '''<form method="post" action="/dashboard/schools/manage">
          <input type="hidden" name="schoolId" value="$schoolId"><input type="hidden" name="userId" value="${escape(member['id'] as String)}">
          <button class="secondary" name="intent" value="${member['role'] == 'TEACHER' ? 'revokeTeacher' : 'grantTeacher'}">${member['role'] == 'TEACHER' ? (en ? 'Remove teacher permissions' : 'Lehrkraftrechte entziehen') : (en ? 'Assign teacher role' : 'Als Lehrkraft einsetzen')}</button>
        </form>'''}
        ${member['role'] == 'MEMBER' ? '''<form method="post" action="/dashboard/schools/manage">
          <input type="hidden" name="schoolId" value="$schoolId"><input type="hidden" name="userId" value="${escape(member['id'] as String)}">
          <button class="secondary" name="intent" value="removeMember">${en ? 'Remove member' : 'Mitglied entfernen'}</button>
        </form>''' : ''}
      </div>''').join()}
      <form method="post" action="/dashboard/schools/manage" class="stack"><input type="hidden" name="schoolId" value="$schoolId">
        <label>${en ? 'Email address of a verified account' : 'E-Mail eines verifizierten Kontos'}<input name="email" type="email" maxlength="254" required></label>
        <button name="intent" value="addMember">${en ? 'Add member' : 'Mitglied hinzufügen'}</button>
      </form>
    </section>''' : ''}
    <section class="card stack"><h2>${en ? 'Private school study groups' : 'Schulinterne Lerngruppen'}</h2>
      ${admin ? '''<details><summary>${en ? 'Create a study group' : 'Lerngruppe anlegen'}</summary>
        <form method="post" action="/dashboard/schools/manage" class="stack">
          <input type="hidden" name="schoolId" value="$schoolId">${groupFields(en)}
          <button name="intent" value="createGroup">${en ? 'Create group' : 'Gruppe erstellen'}</button>
        </form></details>''' : ''}
      ${groups.isEmpty ? '<p>${en ? 'This school has no study groups yet.' : 'Für diese Schule gibt es noch keine Lerngruppen.'}</p>' : ''}
      ${groups.map((group) => '''<article class="card stack break"><h3>${escape(group['name'] as String)}</h3>
        <p>${escape(group['subject'] as String)} · ${group['members']}/${group['capacity']} ${en ? 'places' : 'Plätze'}</p>
        <p>${escape(group['description'] as String)}</p>
        ${group['joined'] == true ? groupChatLink(group['id'] as String, en) : ''}
        <form method="post" action="/dashboard/schools/membership"><input type="hidden" name="schoolId" value="$schoolId">
          <input type="hidden" name="groupId" value="${escape(group['id'] as String)}">
          <button name="intent" value="${group['joined'] == true ? 'leave' : 'join'}">${group['joined'] == true ? (en ? 'Leave group' : 'Gruppe verlassen') : (en ? 'Join group' : 'Gruppe beitreten')}</button>
        </form>
        ${admin ? '''<details><summary>${en ? 'Manage group' : 'Gruppe verwalten'}</summary>
          <form method="post" action="/dashboard/schools/manage" class="stack">
            <input type="hidden" name="schoolId" value="$schoolId"><input type="hidden" name="groupId" value="${escape(group['id'] as String)}">
            ${groupFields(en, group)}<button name="intent" value="editGroup">${en ? 'Save changes' : 'Änderungen speichern'}</button>
          </form>
          <form method="post" action="/dashboard/schools/manage"><input type="hidden" name="schoolId" value="$schoolId">
            <input type="hidden" name="groupId" value="${escape(group['id'] as String)}"><button class="secondary" name="intent" value="deleteGroup">${en ? 'Delete group' : 'Gruppe löschen'}</button>
          </form>
        </details>''' : ''}
      </article>''').join()}
    </section>
  </div>''';
}

String adminRename(
  String id,
  String intent,
  String name,
  String label,
  int maxLength,
) =>
    '''<details><summary>$label ändern</summary>
  <form method="post" action="/admin/manage" class="stack"><input type="hidden" name="id" value="${escape(id)}">
    <label>$label<input name="name" value="${escape(name)}" minlength="2" maxlength="$maxLength" required></label>
    <button name="intent" value="$intent">$label speichern</button>
  </form></details>''';

String tutorApplicationPage(
  String agreement,
  UserAccount? user,
  String? status,
  String? result,
) {
  final responsibilityDate = DateTime.now().toUtc().toIso8601String().substring(
    0,
    10,
  );
  final messages = {
    'invalid':
        'Gib ein gültiges Geburtsdatum an und bestätige beide Bedingungen.',
    'guardianEmail': 'Gib für die Elternzustimmung eine gültige E-Mail-Adresse ein, die sich von deiner eigenen unterscheidet.',
    'mailUnavailable': 'Die Zustimmungsanfrage konnte nicht versendet werden. Bitte versuche es später erneut.',
    'wait': 'Die Anfrage kann frühestens nach fünf Minuten erneut versendet werden.',
    'sent': 'Die Zustimmungsanfrage wurde per E-Mail verschickt.',
    'exists': 'Deine Bewerbung wird bereits geprüft. Bitte warte auf eine Entscheidung.',
  };
  final states = {
    'AWAITING_GUARDIAN':
        'Deine Bewerbung wartet auf die Zustimmung eines Sorgeberechtigten.',
    'PENDING_REVIEW': 'Deine Bewerbung liegt der Verwaltung zur Prüfung vor.',
    'GUARDIAN_DECLINED': 'Die Zustimmung zur Tutorentätigkeit wurde abgelehnt.',
    'APPROVED': 'Deine Tutorenberechtigung ist freigeschaltet.',
    'REJECTED': 'Deine Bewerbung wurde abgelehnt.',
  };
  final message = messages[result];
  return '''
  <div class="stack" lang="de">
    <section class="card stack narrow">
      <h1>Als Tutor bewerben</h1>
      ${message == null ? '' : '<p role="status">$message</p>'}
      ${user == null
      ? '<p><a class="button" href="/login?next=%2FTutor">Zur Bewerbung anmelden</a></p>'
      : status == null || status == 'REJECTED' || status == 'GUARDIAN_DECLINED' || status == 'APPROVED'
      ? '''
        ${status == null ? '' : '<p role="status">${states[status]} Du kannst dich erneut bewerben.</p>'}
        ${status == 'APPROVED' ? '<p>Bei einer erneuten Bewerbung wird deine Tutorenberechtigung bis zur erneuten Prüfung pausiert.</p>' : ''}
        <form class="stack" method="post" action="/Tutor/apply">
          <label>Geburtsdatum<input type="date" name="birthDate" autocomplete="bday" required></label>
          <label>E-Mail eines Sorgeberechtigten (wenn du unter 18 bist)
            <input type="email" name="guardianEmail" maxlength="254">
          </label>
          <label class="cluster"><input type="checkbox" name="terms" value="accepted" required>
            <span>Ich akzeptiere die <a href="/terms?lang=de" target="_blank" rel="noopener">Nutzungsbedingungen</a>.</span>
          </label>
          <label class="cluster"><input type="checkbox" name="agreement" value="$tutorAgreementVersion" required>
            <span>Ich akzeptiere die <a href="#tutor-agreement">Tutorenvereinbarung</a>.</span>
          </label>
          <section class="card stack" aria-labelledby="responsibility-title">
            <h2 id="responsibility-title">Zustimmung zur Übernahme der Tutorenverantwortung</h2>
            <p>Hiermit bestätige ich, dass ich die Nutzungsbedingungen und die Tutorenvereinbarung von BenConnect vollständig gelesen und verstanden habe.</p>
            <p>Ich erkläre mich ausdrücklich damit einverstanden, bei den von mir eigenständig organisierten Lerngruppen die vereinbarte Aufsichtspflicht über die teilnehmenden Schüler zu übernehmen.</p>
            <p>Ich bestätige, dass ich persönlich geeignet und rechtlich berechtigt bin, diese Aufgabe wahrzunehmen und dass alle erforderlichen Genehmigungen und Zustimmungen vorliegen.</p>
            <p>Ich verpflichte mich, die Teilnehmer angemessen zu beaufsichtigen, Gefahren möglichst zu verhindern, die geltenden gesetzlichen Vorschriften einzuhalten und Schäden sowie besondere Vorfälle ordnungsgemäß zu dokumentieren.</p>
            <p>Mir ist bewusst, dass ich nach den gesetzlichen Vorschriften für Schäden haften kann, die durch eine schuldhafte Verletzung meiner Aufsichts-, Sorgfalts- oder sonstigen Pflichten entstehen.</p>
            <p>Mir ist bekannt, dass BenConnect ausschließlich die digitale Vermittlungsplattform bereitstellt und dadurch keine Aufsichtspflicht für meine Lerngruppen übernimmt.</p>
            <p>Ich akzeptiere diese Vereinbarung verbindlich.</p>
            <label>Vor- und Nachname
              <input name="responsibilityName" value="${escape(user.name)}" minlength="3" maxlength="120" autocomplete="name" required>
            </label>
            <p>Datum: $responsibilityDate (wird beim Absenden gespeichert)</p>
            <label class="cluster"><input type="checkbox" name="responsibility" value="$tutorResponsibilityVersion" required>
              <span>Ich akzeptiere die Tutorenvereinbarung und übernehme die darin geregelten Aufsichts- und Sorgfaltspflichten.</span>
            </label>
          </section>
          <div><button>Bewerbung abschicken</button></div>
        </form>'''
      : '<p role="status">${states[status]}</p>${status == 'AWAITING_GUARDIAN' ? '<form method="post" action="/Tutor/resend"><button class="secondary">Zustimmungsanfrage erneut senden</button></form>' : ''}'}
    </section>
    <div id="tutor-agreement">$agreement</div>
  </div>''';
}

String tutorConsentPage(String token, String? applicant, String? result) {
  final message = switch (result) {
    'approved' =>
      'Ihre Zustimmung wurde gespeichert. BenConnect prüft nun die Bewerbung.',
    'declined' => 'Ihre Ablehnung wurde gespeichert.',
    _ => 'Dieser Link ist ungültig, abgelaufen oder wurde bereits verwendet.',
  };
  return '''
  <section class="stack narrow" lang="de">
    <h1>Elternentscheidung zur Tutorentätigkeit</h1>
    ${applicant == null ? '<p role="status">$message</p>' : '''
      <p>${escape(applicant)} hat sich bei BenConnect als Tutor beworben.</p>
      <p><a href="/tutorenvereinbarung">Tutorenvereinbarung lesen</a></p>
      <form class="card stack" method="post" action="/Tutor/consent">
        <input type="hidden" name="token" value="${escape(token)}">
        <div class="cluster">
          <button name="decision" value="approve">Tutorentätigkeit zustimmen</button>
          <button class="secondary" name="decision" value="decline">Tutorentätigkeit ablehnen</button>
        </div>
      </form>'''}
  </section>''';
}

String tutorAdminPage(
  List<Map<String, dynamic>> applications,
  String? result,
) =>
    '''
  <div class="stack" lang="de">
    <h1>Tutorbewerbungen</h1><p><a href="/admin">Zur Verwaltung</a></p>
    ${result == null ? '' : '<p role="status">${result == 'saved' ? 'Entscheidung gespeichert.' : 'Diese Bewerbung kann derzeit nicht bearbeitet werden.'}</p>'}
    ${applications.isEmpty ? '<p>Keine offenen Tutorbewerbungen.</p>' : ''}
    ${applications.map((application) {
      final ready = application['status'] == 'PENDING_REVIEW';
      final consent = application['guardianConsented'] == true;
      final needsConsent = application['requiresGuardianConsent'] == true;
      return '''<article class="card stack break">
        <h2>${escape(application['name'] as String)}</h2>
        <p>${needsConsent ? (consent ? 'Elternzustimmung liegt vor.' : 'Wartet auf Elternzustimmung.') : 'Elternzustimmung nicht erforderlich.'}</p>
        ${ready ? '''<form class="cluster" method="post" action="/admin/tutors">
          <input type="hidden" name="userId" value="${escape(application['userId'] as String)}">
          <button name="decision" value="approve">Freischalten</button>
          <button class="secondary" name="decision" value="decline">Ablehnen</button>
        </form>''' : ''}
      </article>''';
    }).join()}
  </div>''';

const adminDangerIntents = {
  'deleteGroup',
  'cancelBooking',
  'revoke',
  'deactivateRoom',
  'unverifyProvider',
};

String adminAction(String id, String intent, String label) =>
    '''<form method="post" action="/admin/manage">
  <input type="hidden" name="id" value="${escape(id)}"><button name="intent" value="$intent"${adminDangerIntents.contains(intent) ? ' class="danger"' : ''}>$label</button></form>''';

String adminPage(
  List<Map<String, dynamic>> schools,
  List<Map<String, dynamic>> partners, {
  required String adminId,
  required List<Map<String, dynamic>> users,
  required List<Map<String, dynamic>> groups,
  required List<Map<String, dynamic>> providers,
  required List<Map<String, dynamic>> rooms,
  required List<Map<String, dynamic>> allSchools,
  required List<Map<String, dynamic>> bookings,
  String? result,
}) {
  String section(String id, String title, int count, String body) =>
      '''<section class="card stack admin-section" id="$id">
    <header class="admin-section-head"><h2>$title</h2><span class="badge">$count</span></header>
    $body
  </section>''';
  final jump = [
    ('schulantraege', 'Schulanträge', schools.length),
    ('raumpartner-antraege', 'Raumpartneranträge', partners.length),
    ('konten', 'Konten', users.length),
    ('lerngruppen', 'Lerngruppen', groups.length),
    ('schulmandanten', 'Schulmandanten', allSchools.length),
    ('raumpartner', 'Raumpartner', providers.length),
    ('raeume', 'Räume', rooms.length),
    ('buchungen', 'Buchungen', bookings.length),
  ];
  return '''
<div class="stack admin-page">
  <header class="admin-hero stack">
    <h1>Verwaltung</h1>
    <div class="cluster"><a class="button secondary" href="/dashboard">Zum Dashboard</a><a class="button secondary" href="/admin/partners">Partnerprofile verwalten</a><a class="button secondary" href="/admin/tutors">Tutorbewerbungen</a><a class="button secondary" href="/admin/teachers">Lehrkräfte-Bewerbungen</a></div>
    <nav class="admin-jump" aria-label="Abschnitte">${jump.map((item) => '<a href="#${item.$1}">${item.$2} <span>${item.$3}</span></a>').join()}</nav>
  </header>
  ${result == null ? '' : '<p role="status" class="card admin-status">${result == 'saved'
              ? 'Änderung gespeichert.'
              : result == 'partnerExists'
              ? 'Das Konto hat bereits einen Partnerzugang.'
              : result == 'providerHasBookings'
              ? 'Der Raumpartner hat Buchungen und kann nicht gelöscht werden.'
              : 'Datensatz nicht verfügbar.'}</p>'}
  ${section('schulantraege', 'Offene Schulanträge', schools.length, '''
    ${schools.isEmpty ? '<p>Keine offenen Schulanträge.</p>' : ''}
    ${schools.map((application) => '''<article class="admin-row">
      <div class="admin-row-main stack"><p class="admin-row-title">${escape(application['name'] as String)}</p>
        <p class="muted break">${escape(application['location'] as String)} · ${escape(application['email'] as String)}</p>
        <p class="break">${escape(application['description'] as String)}</p></div>
      <form method="post" action="/admin/review" class="admin-row-actions"><input type="hidden" name="id" value="${escape(application['id'] as String)}">
        <button name="intent" value="approveSchool">Schulantrag genehmigen</button>
        <button class="danger" name="intent" value="rejectSchool">Schulantrag ablehnen</button>
      </form>
    </article>''').join()}''')}
  ${section('raumpartner-antraege', 'Offene Raumpartneranträge', partners.length, '''
    ${partners.isEmpty ? '<p>Keine offenen Anträge.</p>' : ''}
    ${partners.map((application) => '''<article class="admin-row">
      <div class="admin-row-main stack"><p class="admin-row-title">${escape(application['organization'] as String)}</p>
        <p class="muted break">${escape(application['email'] as String)}</p>
        <p class="break">${escape(application['description'] as String)}</p></div>
      <form method="post" action="/admin/review" class="admin-row-actions"><input type="hidden" name="id" value="${escape(application['id'] as String)}">
        <button name="intent" value="approvePartner">Antrag genehmigen</button>
        <button class="danger" name="intent" value="rejectPartner">Antrag ablehnen</button>
      </form>
    </article>''').join()}''')}
  ${section('konten', 'Konten und Rechte', users.length, '''
    <form method="post" action="/admin/manage" class="admin-create">
      <label>Name<input name="name" minlength="2" maxlength="100" required></label>
      <label>Bestätigte E-Mail-Adresse<input name="email" type="email" maxlength="254" required></label>
      <label>Startpasswort<input name="password" type="password" minlength="12" maxlength="128" required></label>
      <button name="intent" value="createAccount">Bestätigtes Konto anlegen</button>
    </form>
    ${users.map((user) => '''<div class="admin-row">
      <div class="admin-row-main"><p class="admin-row-title">${escape(user['name'] as String)} <span class="badge">${user['isAdmin'] == true
        ? 'Admin'
        : user['emailVerified'] == true
        ? 'Bestätigt'
        : 'Unbestätigt'}</span></p>
        <p class="muted break">${escape(user['email'] as String)}</p></div>
      <div class="admin-row-actions">
        ${adminRename(user['id'] as String, 'renameAccount', user['name'] as String, 'Anzeigename', 100)}
        ${user['id'] == adminId ? '' : '''${user['emailVerified'] == true ? adminAction(user['id'] as String, user['isAdmin'] == true ? 'revoke' : 'grant', user['isAdmin'] == true ? 'Adminrechte entziehen' : 'Adminrechte vergeben') : ''}
          ${adminAction(user['id'] as String, 'sessions', 'Sitzungen beenden')}'''}
      </div>
    </div>''').join()}''')}
  ${section('lerngruppen', 'Lerngruppen', groups.length, '''
    ${groups.isEmpty ? '<p>Keine Lerngruppen vorhanden.</p>' : ''}
    ${groups.map((group) => '''<div class="admin-row">
      <div class="admin-row-main"><p class="admin-row-title">${escape(group['name'] as String)}</p></div>
      <div class="admin-row-actions">
        <details><summary>Gruppe bearbeiten</summary><form method="post" action="/admin/manage" class="stack">
          <input type="hidden" name="id" value="${escape(group['id'] as String)}">${groupFields(false, group)}
          <button name="intent" value="editGroup">Speichern</button>
        </form></details>
        ${adminAction(group['id'] as String, 'deleteGroup', 'Gruppe löschen')}
      </div>
    </div>''').join()}''')}
  ${section('schulmandanten', 'Schulmandanten', allSchools.length, '''
    <form method="post" action="/admin/manage" class="admin-create">
      <label>Schulname<input name="name" minlength="2" maxlength="120" required></label>
      <label>E-Mail des Schuladministrators<input name="administratorEmail" type="email" maxlength="254" required></label>
      <button name="intent" value="createSchool">Schule anlegen</button>
    </form>
    ${allSchools.map((school) => '''<div class="admin-row">
      <div class="admin-row-main"><p class="admin-row-title">${escape(school['name'] as String)} <span class="badge">${school['members']} Mitglieder</span></p></div>
      <div class="admin-row-actions">
        ${adminRename(school['id'] as String, 'renameSchool', school['name'] as String, 'Schulname', 120)}
        <form method="post" action="/admin/manage" class="admin-create">
          <input type="hidden" name="id" value="${escape(school['id'] as String)}">
          <label>E-Mail eines verifizierten Kontos<input name="email" type="email" maxlength="254" required></label>
          <button name="intent" value="addSchoolAdmin">Schuladmin hinzufügen</button>
          <button class="secondary" name="intent" value="removeSchoolAdmin">Schuladminrechte entziehen</button>
        </form>
      </div>
    </div>''').join()}''')}
  ${section('raumpartner', 'Raumpartner', providers.length, '''
    <form method="post" action="/admin/manage" class="admin-create">
      <label>Name<input name="name" minlength="2" maxlength="100" required></label>
      <button name="intent" value="createProvider">Raumpartner anlegen</button>
    </form>
    ${providers.map((provider) => '''<div class="admin-row">
      <div class="admin-row-main"><p class="admin-row-title">${escape(provider['name'] as String)}</p></div>
      <div class="admin-row-actions">
        ${adminRename(provider['id'] as String, 'renameProvider', provider['name'] as String, 'Name der Einrichtung', 100)}
        ${adminAction(provider['id'] as String, provider['verified'] == true ? 'unverifyProvider' : 'verifyProvider', provider['verified'] == true ? 'Verifizierung entziehen' : 'Raumpartner verifizieren')}
        <form method="post" action="/admin/manage" class="admin-create"><input type="hidden" name="id" value="${escape(provider['id'] as String)}">
          <label>Konto<select name="userId" required>
            ${users.where((user) => user['emailVerified'] == true).map((user) => '<option value="${escape(user['id'] as String)}">${escape(user['email'] as String)}</option>').join()}
          </select></label>
          <button name="intent" value="addPartner">Zugang vergeben</button>
          <button class="secondary" name="intent" value="removePartner">Zugang entziehen</button>
        </form>
        <details><summary>Raumpartner löschen</summary>
          <form method="post" action="/admin/manage" class="stack"><input type="hidden" name="id" value="${escape(provider['id'] as String)}">
            <label><input type="checkbox" name="confirm" value="yes" required> Endgültig löschen, inklusive Räumen und Zugängen</label>
            <button class="danger" name="intent" value="deleteProvider">Raumpartner endgültig löschen</button>
          </form>
        </details>
      </div>
    </div>''').join()}
    <a href="/provider">Räume und Zeitfenster im Partnerportal verwalten</a>''')}
  ${section('raeume', 'Räume', rooms.length, '''
    ${rooms.isEmpty ? '<p>Keine Räume vorhanden.</p>' : ''}
    ${rooms.map((room) => '''<div class="admin-row">
      <div class="admin-row-main"><p class="admin-row-title">${escape(room['name'] as String)} <span class="badge">${escape(room['providerName'] as String)}</span></p></div>
      <div class="admin-row-actions">
        ${adminRename(room['id'] as String, 'renameRoom', room['name'] as String, 'Raumname', 100)}
        ${adminAction(room['id'] as String, room['active'] == true ? 'deactivateRoom' : 'activateRoom', room['active'] == true ? 'Raum deaktivieren' : 'Raum aktivieren')}
      </div>
    </div>''').join()}''')}
  ${section('buchungen', 'Buchungen', bookings.length, '''
    ${bookings.isEmpty ? '<p>Keine Buchungen vorhanden.</p>' : ''}
    ${bookings.map((booking) => '''<div class="admin-row">
      <div class="admin-row-main"><p class="admin-row-title">${escape(booking['roomName'] as String)} · ${escape(booking['startLocal'] as String)}</p>
        <p class="muted break">${escape(booking['number'] as String)} · ${escape(booking['status'] as String)}</p></div>
      <div class="admin-row-actions">
        ${booking['status'] == 'CONFIRMED' && (booking['start'] as DateTime).isAfter(DateTime.now()) ? adminAction(booking['id'] as String, 'cancelBooking', 'Buchung stornieren') : ''}
      </div>
    </div>''').join()}''')}
</div>''';
}


String classesPage(
  Map<String, dynamic> school,
  String userId,
  List<Map<String, dynamic>> classes,
  List<Map<String, dynamic>> roster,
  List<Map<String, dynamic>> teachers,
  bool en,
  bool canPrepareAccounts, {
  String? result,
}) {
  final schoolId = school['id'] as String;
  final role = school['role'] as String;
  final admin = role == 'ADMIN';
  final manages = admin || role == 'TEACHER';
  final messages = <String, String>{
    'saved': en ? 'Changes saved.' : 'Änderung gespeichert.',
    'invalid': en ? 'Check the details you entered.' : 'Prüfe die Eingaben.',
    'accountCreated': en
        ? 'School account created and assigned to the class.'
        : 'Schulkonto angelegt und der Klasse zugeordnet.',
    'accountExists': en
        ? 'An account already exists for this address.'
        : 'Für diese Adresse gibt es bereits ein Konto.',
    'memberMissing': en
        ? 'No eligible school member was found.'
        : 'Für diese Klasse ist kein passendes Schulmitglied verfügbar.',
    'teacherMissing': en
        ? 'Choose a teacher or administrator from this school.'
        : 'Wähle eine Lehrkraft oder Schuladministration aus dieser Schule.',
    'registrationClosed': en
        ? 'New accounts cannot be verified right now.'
        : 'Neue Konten können derzeit nicht bestätigt werden.',
  };
  return '''<div class="stack"><a href="/dashboard/schools/$schoolId">${escape(school['name'] as String)}</a>
    <h1>${en ? 'Classes' : 'Klassen'}</h1>
    ${messages[result] == null ? '' : '<p role="status">${messages[result]}</p>'}
    ${manages ? '''<form method="post" action="/dashboard/schools/classes/manage" class="card stack">
      <input type="hidden" name="schoolId" value="$schoolId">
      <label>${en ? 'Class name' : 'Klassenname'}<input name="name" minlength="2" maxlength="80" required></label>
      <button name="intent" value="createClass">${en ? 'Create class' : 'Klasse anlegen'}</button>
    </form>''' : ''}
    ${classes.isEmpty ? '<p>${en ? 'No classes have been assigned to your account yet.' : 'Deinem Konto sind noch keine Klassen zugeordnet.'}</p>' : ''}
    ${classes.map((classroom) {
    final classId = classroom['id'] as String;
    final canManage = admin || (role == 'TEACHER' && classroom['teacherId'] == userId);
    final members = roster.where((item) => item['classId'] == classId).toList();
    return '''<article class="card stack" id="class-$classId"><h2>${escape(classroom['name'] as String)}</h2>
        <p>${en ? 'Teacher' : 'Lehrkraft'} ${escape(classroom['teacherName'] as String)}</p>
        ${canManage ? '''<details><summary>${en ? 'Manage class' : 'Klasse verwalten'}</summary>
          <form method="post" action="/dashboard/schools/classes/manage" class="stack">
            <input type="hidden" name="schoolId" value="$schoolId"><input type="hidden" name="classId" value="$classId">
            <label>${en ? 'Class name' : 'Klassenname'}<input name="name" value="${escape(classroom['name'] as String)}" minlength="2" maxlength="80" required></label>
            <button name="intent" value="rename">${en ? 'Save class name' : 'Klassenname speichern'}</button>
          </form>
          ${admin ? '''<form method="post" action="/dashboard/schools/classes/manage" class="stack">
            <input type="hidden" name="schoolId" value="$schoolId"><input type="hidden" name="classId" value="$classId">
            <label>${en ? 'Class teacher' : 'Verantwortliche Lehrkraft'}<select name="userId" required>
              ${teachers.map((teacher) => '<option value="${escape(teacher['userId'] as String)}">${escape(teacher['name'] as String)}</option>').join()}
            </select></label><button name="intent" value="transfer">${en ? 'Transfer class' : 'Klasse übertragen'}</button>
          </form>''' : ''}
        </details><h3>${en ? 'Class members' : 'Klassenmitglieder'}</h3>
        ${members.isEmpty ? '<p>${en ? 'This class has no members yet.' : 'Dieser Klasse sind noch keine Mitglieder zugeordnet.'}</p>' : ''}
        ${members.map((member) => '''<div><p>${escape(member['name'] as String)}${member['emailVerified'] == true ? '' : (en ? ' · Email verification pending' : ' · E-Mail-Bestätigung ausstehend')}</p>
          <form method="post" action="/dashboard/schools/classes/manage"><input type="hidden" name="schoolId" value="$schoolId">
            <input type="hidden" name="classId" value="$classId"><input type="hidden" name="userId" value="${escape(member['userId'] as String)}">
            <button class="secondary" name="intent" value="removeMember">${en ? 'Remove from class' : 'Aus der Klasse entfernen'}</button>
          </form></div>''').join()}
        <details><summary>${en ? 'Add a school member' : 'Schulmitglied zuordnen'}</summary>
          <form method="post" action="/dashboard/schools/classes/manage" class="stack">
            <input type="hidden" name="schoolId" value="$schoolId"><input type="hidden" name="classId" value="$classId">
            <label>${en ? 'School member’s email address' : 'E-Mail des Schulmitglieds'}<input name="email" type="email" maxlength="254" required></label>
            <button name="intent" value="addMember">${en ? 'Assign to class' : 'Der Klasse zuordnen'}</button>
          </form>
        </details>
        ${canPrepareAccounts ? '''<details><summary>${en ? 'Create a new account for the class' : 'Neues Konto für die Klasse anlegen'}</summary>
          <form method="post" action="/dashboard/schools/classes/manage" class="stack">
            <input type="hidden" name="schoolId" value="$schoolId"><input type="hidden" name="classId" value="$classId">
            <label>${en ? 'Display name' : 'Anzeigename'}<input name="name" minlength="2" maxlength="60" required></label>
            <label>${en ? 'Email address for the new account' : 'E-Mail-Adresse für das neue Konto'}<input name="email" type="email" maxlength="254" required></label>
            <button name="intent" value="createAccount">${en ? 'Create account for class' : 'Konto für die Klasse anlegen'}</button>
          </form><a href="/register">${en ? 'Open registration' : 'Zur Registrierungsseite'}</a>
        </details>''' : ''}''' : ''}
      </article>''';
  }).join()}
  </div>''';
}

String schoolApplicationPage(
  Map<String, dynamic>? application,
  bool en, {
  String? result,
}) {
  final status = application?['status'];
  final name = escape(application?['name'] as String? ?? '');
  return '''<div class="stack narrow"><a href="/dashboard/schools">${en ? 'My schools' : 'Meine Schulen'}</a>
    <h1>${en ? 'Apply for a school workspace' : 'Schule beantragen'}</h1>
    ${result == 'invalid' ? '<p role="alert">${en ? 'Check the details and confirm that you are authorized to represent the school.' : 'Prüfe die Angaben und bestätige, dass du die Schule vertreten darfst.'}</p>' : ''}
    ${result == 'exists' ? '<p role="status">${en ? 'Your account already has an open or approved school application.' : 'Für dein Konto liegt bereits ein offener oder genehmigter Schulantrag vor.'}</p>' : ''}
    ${status == 'PENDING' ? '<p>${en ? 'Your application for ' : 'Dein Antrag für '}$name${en ? ' is under review.' : ' wird geprüft.'}</p>' : ''}
    ${status == 'APPROVED' ? '<p>${en ? 'Your application for ' : 'Dein Antrag für '}$name${en ? ' was approved. Open your workspace under My schools.' : ' wurde genehmigt. Deinen Schulbereich findest du unter „Meine Schulen“.'}</p>' : ''}
    ${status == 'REJECTED' ? '<p>${en ? 'Your last application was declined. You can apply again.' : 'Dein letzter Antrag wurde abgelehnt. Du kannst einen neuen Antrag einreichen.'}</p>' : ''}
    ${status == null || status == 'REJECTED' ? '''<form method="post" action="/dashboard/schools/apply" class="card stack">
      <label>${en ? 'School name' : 'Schulname'}<input name="name" minlength="2" maxlength="120" required></label>
      <label>${en ? 'School location' : 'Ort der Schule'}<input name="location" minlength="2" maxlength="120" required></label>
      <label>${en ? 'Your role and intended use' : 'Deine Rolle und der geplante Einsatz'}<textarea name="description" minlength="10" maxlength="1000" required></textarea></label>
      <label><span><input name="authorized" type="checkbox" required> ${en ? 'I am authorized to represent the school.' : 'Ich darf die Schule vertreten.'}</span></label>
      <button>${en ? 'Submit application' : 'Antrag einreichen'}</button>
    </form>''' : ''}
  </div>''';
}

String partnerApplicationPage(
  Map<String, dynamic>? application,
  bool membership,
  bool en, {
  String? result,
}) {
  final status = application?['status'];
  final name = escape(application?['organization'] as String? ?? '');
  return '''<div class="stack narrow"><h1>${en ? 'Become a room provider' : 'Raumpartner werden'}</h1>
    <a href="/provider">${en ? 'Open provider portal' : 'Zum Partnerportal'}</a>
    ${result == 'invalid' ? '<p role="alert">${en ? 'Check your details and confirm both statements.' : 'Prüfe deine Angaben und die beiden Bestätigungen.'}</p>' : ''}
    ${result == 'exists' ? '<p role="status">${en ? 'Your account already has an application or provider access.' : 'Für dein Konto liegt bereits ein Antrag oder Partnerzugang vor.'}</p>' : ''}
    ${status == 'PENDING' ? '<p role="status">${en ? 'Your application for ' : 'Dein Antrag für '}$name${en ? ' is under review.' : ' wird geprüft.'}</p>' : ''}
    ${status == 'APPROVED' ? '<p role="status">${en ? 'Your application for ' : 'Dein Antrag für '}$name${en ? ' was approved.' : ' wurde genehmigt.'}</p>' : ''}
    ${status == 'REJECTED' ? '<p>${en ? 'Your last application was declined. You can apply again.' : 'Dein letzter Antrag wurde abgelehnt. Du kannst einen neuen Antrag einreichen.'}</p>' : ''}
    ${membership && application == null ? '<p>${en ? 'Your account is already linked to a room provider.' : 'Dein Konto hat bereits eine Partnerzuordnung.'}</p>' : ''}
    ${!membership && (status == null || status == 'REJECTED') ? '''<form method="post" action="/provider/apply" class="card stack">
      <label>${en ? 'Organization' : 'Einrichtung'}<input name="organization" minlength="2" maxlength="100" required></label>
      <label>${en ? 'Which study rooms would you like to offer?' : 'Welche Lernräume möchtet ihr anbieten?'}<textarea name="description" minlength="10" maxlength="1000" required></textarea></label>
      <label><span><input name="authorized" type="checkbox" required> ${en ? 'I am authorized to represent the organization.' : 'Ich darf die Einrichtung vertreten.'}</span></label>
      <label><span><input name="free" type="checkbox" required> ${en ? 'The study rooms will be offered free of charge.' : 'Die Lernräume werden kostenlos angeboten.'}</span></label>
      <button>${en ? 'Submit application' : 'Antrag einreichen'}</button>
    </form>''' : ''}
  </div>''';
}

String partnerProfiles(List<Map<String, dynamic>> profiles, bool en) =>
    profiles.isEmpty
    ? ''
    : '<div class="grid">${profiles.map((profile) {
        final website = Uri.tryParse(profile['website'] as String? ?? '');
        final safeWebsite = website != null && website.scheme == 'https' && website.host.isNotEmpty && website.userInfo.isEmpty ? website.toString() : null;
        return '''<article class="card stack break">
      ${profile['hasLogo'] == true ? '<img src="/api/partner-logos/${escape(profile['id'] as String)}" alt="" width="160" height="80" style="object-fit:contain;object-position:left;width:160px;height:80px">' : ''}
      <h2>${escape(profile['name'] as String)}</h2><p>${escape(profile['description'] as String)}</p>
      ${safeWebsite == null ? '' : '<a href="${escape(safeWebsite)}" rel="noopener noreferrer">${en ? 'Visit ' : 'Website von '}${escape(profile['name'] as String)}</a>'}
    </article>''';
      }).join()}</div>';

String dateTimeHelp(bool en) => en
    ? 'Times are in Europe/Berlin, in steps of 15 minutes.'
    : 'Zeiten in Europe/Berlin, in Schritten von 15 Minuten.';

String providerPage(
  List<Map<String, dynamic>> providers,
  Map<String, List<Map<String, dynamic>>> rooms,
  Map<String, List<Map<String, dynamic>>> windows,
  Map<String, dynamic>? booking,
  String? number,
  bool en, {
  String? result,
}) {
  if (providers.isEmpty)
    return '''<div class="stack"><h1>${en ? 'Room provider portal' : 'Raumpartnerportal'}</h1>
    <p>${en ? 'Your account is not associated with a verified room provider.' : 'Dein Konto ist keinem verifizierten Raumpartner zugeordnet.'}</p>
    <a href="/provider/apply">${en ? 'Become a room provider' : 'Raumpartner werden'}</a></div>''';
  final feedback = <String, String>{
    'invalid': en
        ? 'Check your details, confirmations and time slots.'
        : 'Prüfe deine Angaben, Freigaben und Zeitfenster.',
    'denied': en
        ? 'You do not have permission to change this entry.'
        : 'Für diesen Eintrag fehlt die Berechtigung.',
    'renamed': en ? 'Name saved.' : 'Name gespeichert.',
    'created': en
        ? 'Room created. You can now add an available time slot.'
        : 'Raum erstellt. Gib jetzt ein Zeitfenster frei.',
    'availability': en ? 'Time slot published.' : 'Zeitfenster freigegeben.',
    'deactivated': en
        ? 'The room is no longer available for new bookings.'
        : 'Der Raum steht für neue Buchungen nicht mehr zur Verfügung.',
  };
  final roomCount = providers.fold<int>(
    0,
    (sum, p) => sum + (rooms[p['id']]?.length ?? 0),
  );
  final slotCount = windows.values.fold<int>(
    0,
    (sum, list) => sum + list.length,
  );
  final hero =
      '''<header class="dashboard-hero">
      <p class="dashboard-kicker">${en ? 'Partner portal' : 'Partnerportal'}</p>
      <h1 class="break">${en ? 'Room provider portal' : 'Raumpartnerportal'}</h1>
      <p class="dashboard-intro">${en ? '$roomCount rooms · $slotCount upcoming time slots' : '$roomCount Räume · $slotCount kommende Zeitfenster'}</p>
    </header>''';
  final status = feedback[result] == null
      ? ''
      : '<p class="notice" role="status">${feedback[result]}</p>';
  final bookingCheck =
      '''<section class="card stack">
      <h2>${en ? 'Check a booking' : 'Buchung prüfen'}</h2>
      <form method="get" class="inline-form">
        <label>${en ? 'Booking reference' : 'Buchungsnummer'}<input name="number" maxlength="36" required autocomplete="off"></label>
        <button>${en ? 'Check booking' : 'Buchung prüfen'}</button>
      </form>
      ${number == null || booking != null ? '' : '<p class="notice" role="status">${en ? 'No booking with that reference was found for your organization.' : 'Für deinen Partnerzugang wurde keine Buchung mit dieser Nummer gefunden.'}</p>'}
      ${booking == null ? '' : '''<article class="card room-card">
        <h3>${escape(booking['roomName'] as String)}</h3>
        <p><span class="badge">${escape(booking['status'] as String)}</span> ${escape(booking['attendees'].toString())} ${en ? 'people' : 'Personen'}</p>
        <p>${escape(booking['startLocal'] as String)} ${en ? 'to' : 'bis'} ${escape(booking['endLocal'] as String)}</p>
        <p class="muted break">${en ? 'Booking reference' : 'Buchungsnummer'} ${escape(booking['number'] as String)}</p>
      </article>'''}
    </section>''';
  final providerSections = providers.map((provider) {
    final providerId = provider['id'] as String;
    final providerRooms = rooms[providerId] ?? [];
    final roomCards = providerRooms.isEmpty
        ? '<p class="muted">${en ? 'No active rooms.' : 'Keine aktiven Räume.'}</p>'
        : providerRooms.map((room) {
            final roomId = room['id'] as String;
            final slots = windows[roomId] ?? [];
            final slotList = slots.isEmpty
                ? '<p class="muted">${en ? 'This room has no upcoming time slots.' : 'Für diesen Raum sind keine kommenden Zeitfenster freigegeben.'}</p>'
                : '<ul class="slot-list">${slots.map((slot) => '<li>${escape(slot['startLocal'] as String)} ${en ? 'to' : 'bis'} ${escape(slot['endLocal'] as String)}</li>').join()}</ul>';
            return '''<article class="card room-card" id="room-${escape(roomId)}">
            <h3>${escape(room['name'] as String)}</h3>
            <p class="muted">${en ? 'Available time slots (Europe/Berlin)' : 'Freigegebene Zeitfenster (Europe/Berlin)'}</p>
            $slotList
            <details class="manage">
              <summary>${en ? 'Manage room' : 'Raum verwalten'}</summary>
              <form method="post" action="/provider/rooms/rename" class="stack">
                <input type="hidden" name="id" value="${escape(roomId)}">
                <label>${en ? 'Room name' : 'Raumname'}<input name="name" value="${escape(room['name'] as String)}" minlength="2" maxlength="100" required></label>
                <button class="secondary">${en ? 'Save room name' : 'Raumname speichern'}</button>
              </form>
              <form method="post" action="/provider/rooms/availability" class="stack">
                <input type="hidden" name="roomId" value="${escape(roomId)}">
                <div class="datetime-pair">
                  <label>${en ? 'Start' : 'Beginn'}<input type="datetime-local" name="start" step="900" required></label>
                  <label>${en ? 'End' : 'Ende'}<input type="datetime-local" name="end" step="900" required></label>
                </div>
                <p class="muted hint">${dateTimeHelp(en)} ${en ? 'A time slot lasts between 15 minutes and 24 hours.' : 'Ein Zeitfenster dauert mindestens 15 Minuten und höchstens 24 Stunden.'}</p>
                <button>${en ? 'Publish time slot' : 'Zeitfenster freigeben'}</button>
              </form>
              <form method="post" action="/provider/rooms/deactivate">
                <input type="hidden" name="roomId" value="${escape(roomId)}">
                <button class="danger">${en ? 'Disable new bookings for this room' : 'Neue Buchungen für diesen Raum deaktivieren'}</button>
              </form>
            </details>
          </article>''';
          }).join();
    return '''<section class="card stack provider-section">
      <div class="section-head"><h2>${escape(provider['name'] as String)}</h2></div>
      <details class="create">
        <summary>${en ? 'List a free room' : 'Kostenlosen Raum bereitstellen'}</summary>
        <form method="post" action="/provider/rooms/create" class="stack">
          <input type="hidden" name="providerId" value="${escape(providerId)}">
          <label>${en ? 'Room name' : 'Raumname'}<input name="name" minlength="2" maxlength="100" required></label>
          <label>${en ? 'Public location with postcode' : 'Öffentlicher Standort mit Postleitzahl'}<input name="location" minlength="3" maxlength="250" required></label>
          <label>${en ? 'Access instructions' : 'Zugang vor Ort'}<textarea name="access" minlength="5" maxlength="1000" required></textarea></label>
          <label>${en ? 'Capacity' : 'Kapazität'}<input type="number" name="capacity" min="1" max="100" inputmode="numeric" required></label>
          <label class="check"><input name="free" type="checkbox" required> <span>${en ? 'Booking and use are completely free.' : 'Reservierung und Nutzung sind vollständig kostenlos.'}</span></label>
          <label class="check"><input name="openAccess" type="checkbox" required> <span>${en ? 'This room has no additional age, supervision or approval requirements.' : 'Für diesen Raum gelten keine zusätzlichen Alters-, Aufsichts- oder Genehmigungsanforderungen.'}</span></label>
          <button>${en ? 'Create room' : 'Raum erstellen'}</button>
        </form>
      </details>
      <div class="room-grid">$roomCards</div>
    </section>''';
  }).join();
  return '''<div class="stack provider-portal">
    $hero
    $status
    $bookingCheck
    $providerSections
  </div>''';
}

String groupFields(bool en, [Map<String, dynamic>? group]) =>
    '''
  <label>${en ? 'Name' : 'Name'}<input name="name" value="${escape(group?['name'] as String? ?? '')}" minlength="3" maxlength="80" required></label>
  <label>${en ? 'Subject' : 'Unterrichtsfach'}<input name="subject" value="${escape(group?['subject'] as String? ?? '')}" minlength="2" maxlength="60" required></label>
  <label>${en ? 'Description' : 'Beschreibung'}<textarea name="description" minlength="10" maxlength="1000" required>${escape(group?['description'] as String? ?? '')}</textarea></label>
  <label>${en ? 'Capacity' : 'Teilnehmerlimit'}<input type="number" name="capacity" value="${group?['capacity'] ?? 10}" min="2" max="50" required></label>
''';

Map<String, String> groupResultMessages(bool en) => <String, String>{
    'invalid': en
        ? 'Check the study group details.'
        : 'Prüfe die Angaben zur Lerngruppe.',
    'created': en ? 'Study group created.' : 'Lerngruppe erstellt.',
    'deleted': en ? 'Study group deleted.' : 'Lerngruppe gelöscht.',
    'join': en
        ? 'You joined the study group.'
        : 'Du bist der Lerngruppe beigetreten.',
    'leave': en
        ? 'You left the study group.'
        : 'Du hast die Lerngruppe verlassen.',
    'full': en ? 'This study group is full.' : 'Diese Lerngruppe ist voll.',
    'missing': en
        ? 'This study group is unavailable.'
        : 'Die Lerngruppe ist nicht verfügbar.',
    'edited': en
        ? 'Study group updated.'
        : 'Die Lerngruppe wurde aktualisiert.',
    'capacity': en
        ? 'Capacity cannot be lower than the current membership.'
        : 'Das Limit muss die vorhandenen Mitglieder einschließen.',
    'owner': en
        ? 'Group owners can delete their own group.'
        : 'Gruppeninhaber können ihre eigene Gruppe löschen.',
    'invited': en ? 'Invitation sent.' : 'Einladung gesendet.',
    'duplicate': en
        ? 'This person has already been invited.'
        : 'Diese Person ist bereits eingeladen.',
    'member': en
        ? 'This person is already a member.'
        : 'Diese Person ist bereits Mitglied.',
    'unknown': en
        ? 'This account is not available for invitations.'
        : 'Dieses Konto kann nicht eingeladen werden.',
    'declined': en ? 'Invitation declined.' : 'Einladung abgelehnt.',
    'joined': en
        ? 'You joined the study group.'
        : 'Du bist der Lerngruppe beigetreten.',
    'revoked': en
        ? 'Invitation link revoked.'
        : 'Einladungslink widerrufen.',
  };

String groupsPage(
  List<Map<String, dynamic>> groups,
  String query,
  bool en, {
  String? result,
  List<Map<String, dynamic>> invitations = const [],
}) {
  final messages = groupResultMessages(en);
  return '''
<div class="stack"><h1>${en ? 'Study groups' : 'Lerngruppen'}</h1>
  ${messages[result] == null ? '' : '<p role="status">${messages[result]}</p>'}
  ${invitations.isEmpty ? '' : '''<section class="card stack"><h2>${en ? 'Invitations' : 'Einladungen'}</h2>
    ${invitations.map((invitation) => '''<article class="stack break">
      <h3>${escape(invitation['groupName'] as String)}</h3>
      <p>${escape(invitation['subject'] as String)} · ${en ? 'Invited by' : 'Eingeladen von'} ${escape(invitation['inviterName'] as String)}</p>
      <form method="post" action="/dashboard/groups/invitation" class="cluster">
        <input type="hidden" name="invitationId" value="${escape(invitation['id'] as String)}">
        <button name="intent" value="accept">${en ? 'Accept' : 'Annehmen'}</button>
        <button class="secondary" name="intent" value="decline">${en ? 'Decline' : 'Ablehnen'}</button>
      </form>
    </article>''').join()}
  </section>'''}
  <form method="get" class="cluster"><label>${en ? 'Search by subject' : 'Nach Unterrichtsfach suchen'}<input name="q" value="${escape(query)}" maxlength="80"></label><button>${en ? 'Search' : 'Suchen'}</button></form>
  <details class="card"><summary>${en ? 'Create a study group' : 'Lerngruppe erstellen'}</summary>
    <form method="post" action="/dashboard/groups/create" class="stack">${groupFields(en)}<button>${en ? 'Create group' : 'Gruppe erstellen'}</button></form>
  </details>
  ${groups.isEmpty ? '<p>${en ? 'No study groups found.' : 'Es wurden keine Lerngruppen gefunden.'}</p>' : ''}
  <div class="grid">${groups.map((group) => '''<article class="card stack break">
    <h2>${escape(group['name'] as String)}</h2>
    <p>${escape(group['subject'] as String)} · ${group['members']}/${group['capacity']} ${en ? 'places' : 'Plätze'}</p>
    <p>${escape(group['description'] as String)}</p>
    ${group['owner'] != null ? groupChatLink(group['id'] as String, en) : ''}
    ${group['owner'] == true ? groupInviteLink(group['id'] as String, en) : ''}
    ${group['owner'] == true
      ? '''<details><summary>${en ? 'Manage group' : 'Gruppe verwalten'}</summary>
      <form method="post" action="/dashboard/groups/edit" class="stack">
        <input type="hidden" name="id" value="${group['id']}">${groupFields(en, group)}<button>${en ? 'Save changes' : 'Änderungen speichern'}</button>
      </form>
      <details><summary>${en ? 'Delete group' : 'Gruppe löschen'}</summary><form method="post" action="/dashboard/groups/delete">
        <input type="hidden" name="id" value="${group['id']}"><button class="secondary">${en ? 'Permanently delete group' : 'Gruppe dauerhaft löschen'}</button>
      </form></details>
    </details>'''
      : group['owner'] == null && (group['members'] as int) >= (group['capacity'] as int)
      ? '<p>${en ? 'This study group is full.' : 'Diese Lerngruppe ist voll.'}</p>'
      : '''<form method="post" action="/dashboard/groups/membership">
      <input type="hidden" name="id" value="${group['id']}">
      <input type="hidden" name="q" value="${escape(query)}">
      <button class="${group['owner'] == null ? '' : 'secondary'}" name="intent" value="${group['owner'] == null ? 'join' : 'leave'}">${group['owner'] == null ? (en ? 'Join group' : 'Gruppe beitreten') : (en ? 'Leave group' : 'Gruppe verlassen')}</button>
    </form>'''}
  </article>''').join()}</div>
</div>''';
}

String groupChatLink(String id, bool en) =>
    '<div><a class="button secondary" href="/dashboard/groups/chat?id=${escape(id)}">'
    '${en ? 'Open group chat' : 'Gruppenchat öffnen'}</a></div>';

String groupInviteLink(String id, bool en) =>
    '<div><a class="button secondary" href="/dashboard/groups/invite?id=${escape(id)}">'
    '${en ? 'Invite members' : 'Mitglieder einladen'}</a></div>';

String _utcMinute(DateTime value) {
  final iso = value.toUtc().toIso8601String();
  return '${iso.substring(0, 10)} ${iso.substring(11, 16)} UTC';
}

String groupInvitePage({
  required String id,
  required String groupName,
  required List<Map<String, dynamic>> candidates,
  required List<Map<String, dynamic>> links,
  required String query,
  required bool en,
  String? result,
  String? newLink,
}) {
  final messages = groupResultMessages(en);
  final safeId = escape(id);
  final searched = query.length >= 3;
  final candidateItems = candidates.map((candidate) {
    final candidateId = escape(candidate['id'] as String);
    return '''<li class="cluster"><span>${escape(candidate['name'] as String)}</span>
      ${candidate['invited'] == true
        ? '<span class="muted">${en ? 'Invited' : 'Eingeladen'}</span>'
        : '''<form method="post" action="/dashboard/groups/invite">
        <input type="hidden" name="id" value="$safeId"><input type="hidden" name="inviteeId" value="$candidateId">
        <button>${en ? 'Invite' : 'Einladen'}</button>
      </form>'''}
    </li>''';
  }).join();
  final linkItems = links.map((link) {
    return '''<li class="cluster"><span>${en ? 'Created' : 'Erstellt'} ${_utcMinute(link['createdAt'] as DateTime)}</span>
      <form method="post" action="/dashboard/groups/invite-link/revoke">
        <input type="hidden" name="id" value="$safeId"><input type="hidden" name="linkId" value="${escape(link['id'] as String)}">
        <button class="secondary">${en ? 'Revoke' : 'Widerrufen'}</button>
      </form>
    </li>''';
  }).join();
  return '''
<div class="stack">
  <h1>${en ? 'Invite members' : 'Mitglieder einladen'}</h1>
  <p class="break">${escape(groupName)}</p>
  ${messages[result] == null ? '' : '<p role="status">${messages[result]}</p>'}
  ${newLink == null ? '' : '''<section class="card stack" role="status">
    <h2>${en ? 'Invitation link created' : 'Einladungslink erstellt'}</h2>
    <p>${en ? 'Share this link. It works once and is shown only now.' : 'Teile diesen Link. Er funktioniert einmal und wird nur jetzt angezeigt.'}</p>
    <p><code class="break">${escape(newLink)}</code></p>
  </section>'''}
  <section class="card stack">
    <h2>${en ? 'Invite by name' : 'Per Name einladen'}</h2>
    <form method="get" action="/dashboard/groups/invite" class="cluster">
      <input type="hidden" name="id" value="$safeId">
      <label>${en ? 'Name (at least 3 characters)' : 'Name (mindestens 3 Zeichen)'}<input name="q" value="${escape(query)}" minlength="3" maxlength="80"></label>
      <button>${en ? 'Search' : 'Suchen'}</button>
    </form>
    ${!searched ? '' : candidates.isEmpty ? '<p>${en ? 'No matching verified accounts.' : 'Keine passenden bestätigten Konten gefunden.'}</p>' : '<ul class="stack">$candidateItems</ul>'}
  </section>
  <section class="card stack">
    <h2>${en ? 'Invitation links' : 'Einladungslinks'}</h2>
    <p>${en ? 'Each link works for one person and does not expire until it is used or revoked.' : 'Jeder Link funktioniert für eine Person und läuft erst ab, wenn er verwendet oder widerrufen wird.'}</p>
    <form method="post" action="/dashboard/groups/invite-link">
      <input type="hidden" name="id" value="$safeId">
      <button>${en ? 'Create invitation link' : 'Einladungslink erstellen'}</button>
    </form>
    ${links.isEmpty ? '<p>${en ? 'No open invitation links.' : 'Keine offenen Einladungslinks.'}</p>' : '<ul class="stack">$linkItems</ul>'}
  </section>
  <p><a href="/dashboard/groups">${en ? 'Back to study groups' : 'Zurück zu den Lerngruppen'}</a></p>
</div>''';
}

String groupJoinPage(
  String token,
  Map<String, dynamic>? preview,
  bool en,
) {
  if (preview == null) {
    return '''<div class="stack narrow"><h1>${en ? 'Invitation' : 'Einladung'}</h1>
    <p>${en ? 'This invitation is invalid or has already been used.' : 'Diese Einladung ist ungültig oder wurde bereits verwendet.'}</p>
    <p><a href="/dashboard/groups">${en ? 'Back to study groups' : 'Zurück zu den Lerngruppen'}</a></p></div>''';
  }
  final joined = preview['joined'] == true;
  final members = preview['members'] as int;
  final capacity = preview['capacity'] as int;
  final full = !joined && members >= capacity;
  final action = joined
      ? '<p>${en ? 'You are already a member.' : 'Du bist bereits Mitglied.'}</p>'
          '<p><a href="/dashboard/groups/chat?id=${escape(preview['id'] as String)}">${en ? 'Open group chat' : 'Gruppenchat öffnen'}</a></p>'
      : full
      ? '<p>${en ? 'This study group is full.' : 'Diese Lerngruppe ist voll.'}</p>'
      : '''<form method="post" action="/dashboard/groups/join" class="stack">
      <input type="hidden" name="token" value="${escape(token)}">
      <button>${en ? 'Join group' : 'Lerngruppe beitreten'}</button>
    </form>''';
  return '''<div class="stack narrow">
    <h1>${en ? 'Study group invitation' : 'Einladung zur Lerngruppe'}</h1>
    <h2 class="break">${escape(preview['name'] as String)}</h2>
    <p>${escape(preview['subject'] as String)} · $members/$capacity ${en ? 'places' : 'Plätze'}</p>
    $action
    <p><a href="/dashboard/groups">${en ? 'Back to study groups' : 'Zurück zu den Lerngruppen'}</a></p>
  </div>''';
}

String groupChatPage(
  String id,
  String groupName,
  String? schoolId,
  List<Map<String, dynamic>> messages,
  String? nextBefore,
  bool en, {
  required bool older,
  required bool invalid,
}) {
  final path = '/dashboard/groups/chat?id=${escape(id)}';
  final back = schoolId == null
      ? '/dashboard/groups'
      : '/dashboard/schools/${escape(schoolId)}';
  final items = messages.reversed.map((message) {
    final author = message['author'] as Map<String, Object?>;
    final createdAt = (message['createdAt'] as DateTime).toUtc();
    final iso = createdAt.toIso8601String();
    final date = iso.substring(0, 10);
    final time = iso.substring(11, 16);
    return '<li class="card stack"><strong>${escape(author['name'] as String)}</strong>'
        '<time class="muted" datetime="$iso">$date $time UTC</time>'
        '<p class="group-chat-text">${escape(message['text'] as String)}</p></li>';
  }).join();
  return '''
  <div class="stack narrow">
    <h1>${en ? 'Group chat' : 'Gruppenchat'}</h1>
    <p class="break">${escape(groupName)}</p>
    <div class="cluster">
      <a href="$back">${en ? 'Back to study groups' : 'Zurück zu den Lerngruppen'}</a>
      <a href="$path">${older ? (en ? 'Latest messages' : 'Neueste Nachrichten') : (en ? 'Refresh chat' : 'Chat aktualisieren')}</a>
      ${nextBefore == null ? '' : '<a href="$path&amp;before=${escape(nextBefore)}">${en ? 'Older messages' : 'Ältere Nachrichten'}</a>'}
    </div>
    ${items.isEmpty ? '<p>${en ? 'No messages to show.' : 'Keine Nachrichten vorhanden.'}</p>' : '<ol class="stack group-chat-list">$items</ol>'}
    ${invalid ? '<p class="error" role="alert">${en ? 'Enter a message of up to 2,000 characters.' : 'Gib eine Nachricht mit bis zu 2.000 Zeichen ein.'}</p>' : ''}
    <form method="post" action="/dashboard/groups/chat" class="card stack">
      <input type="hidden" name="id" value="${escape(id)}">
      <label>${en ? 'Message' : 'Nachricht'}<textarea name="text" maxlength="2000" rows="3" required></textarea></label>
      <div><button>${en ? 'Send message' : 'Nachricht senden'}</button></div>
    </form>
  </div>''';
}

String roomsPage(
  List<Map<String, dynamic>> rooms,
  Map<String, List<Map<String, dynamic>>> windows,
  Map<String, List<Map<String, dynamic>>> bookingOptions,
  String query,
  bool en, {
  String? result,
}) =>
    '''
<div class="stack"><h1>${en ? 'Study rooms' : 'Lernräume'}</h1>
  ${result == null ? '' : '<p role="status">${escape(bookingMessage(result, en))}</p>'}
  <form method="get" class="cluster"><label>${en ? 'Room, location or postcode' : 'Raum, Ort oder Postleitzahl'}<input name="q" value="${escape(query)}" maxlength="80"></label><button>${en ? 'Search' : 'Suchen'}</button></form>
  ${rooms.isEmpty ? '<p>${en ? 'No study rooms match this search.' : 'Für diese Suche sind derzeit keine Lernräume veröffentlicht.'}</p>' : ''}
  <div class="grid">${rooms.map((room) {
      final slots = windows[room['id']] ?? [];
      return '''<article class="card stack break"><h2>${escape(room['name'] as String)}</h2>
      <p>${escape(room['providerName'] as String)} · ${escape(room['location'] as String)}</p>
      <p>${en ? 'Free · up to' : 'Kostenlos · bis zu'} ${room['capacity']} ${en ? 'people' : 'Personen'}</p>
      <p><strong>${en ? 'Access' : 'Zugang'}</strong> ${escape(room['access'] as String)}</p>
      ${slots.isEmpty ? '<p>${en ? 'There are no bookable time slots.' : 'Derzeit sind keine buchbaren Zeitfenster verfügbar.'}</p>' : '''
        <p><strong>${en ? 'Available time slots' : 'Freigegebene Zeitfenster'}</strong></p>
        <ul>${slots.map((slot) => '<li>${escape(slot['startLocal'] as String)} ${en ? 'to' : 'bis'} ${escape(slot['endLocal'] as String)}</li>').join()}</ul>
        <details><summary>${en ? 'Choose a booking time' : 'Buchungszeit wählen'}</summary>
          <form method="post" action="/dashboard/bookings/create" class="stack">
            <input type="hidden" name="roomId" value="${room['id']}">
            <input type="hidden" name="requestKey" value="${newRequestKey()}">
            <label>${en ? 'Start (Europe/Berlin)' : 'Beginn (Europe/Berlin)'}<select name="start" required>
              ${bookingOptions[room['id']]?.map((option) => '<option value="${(option['start'] as DateTime).toUtc().toIso8601String()}">${escape(option['label'] as String)}</option>').join() ?? ''}
            </select></label>
            <label>${en ? 'Duration in minutes' : 'Dauer in Minuten'}<input type="number" name="duration" value="60" min="15" max="120" required></label>
            <label>${en ? 'Participants' : 'Teilnehmende'}<input type="number" name="attendees" value="1" min="1" max="${room['capacity']}" required></label>
            <button>${en ? 'Book for free' : 'Kostenlos reservieren'}</button>
          </form>
        </details>'''}
    </article>''';
    }).join()}</div>
</div>''';

String bookingMessage(String result, bool en) => switch (result) {
  'created' => en ? 'Booking confirmed.' : 'Reservierung bestätigt.',
  'cancelled' => en ? 'Booking cancelled.' : 'Reservierung storniert.',
  'room_unavailable' =>
    en
        ? 'The room is unavailable at this time or for this group size.'
        : 'Der Raum ist für diese Zeit oder Gruppengröße nicht verfügbar.',
  'booking_limit' =>
    en
        ? 'You can have up to three upcoming bookings at a time.'
        : 'Du kannst bis zu drei künftige Reservierungen gleichzeitig haben.',
  'outside_booking_window' =>
    en
        ? 'The booking must be within the next 60 days.'
        : 'Der Termin muss in den nächsten 60 Tagen liegen.',
  'booking_not_cancellable' =>
    en
        ? 'This booking can no longer be cancelled.'
        : 'Dieser Termin kann nicht mehr storniert werden.',
  _ =>
    en
        ? 'The request could not be completed.'
        : 'Die Anfrage konnte nicht abgeschlossen werden.',
};

String bookingsPage(
  List<Map<String, dynamic>> bookings,
  bool calendar,
  bool en, {
  String? result,
}) =>
    '''
<div class="stack"><h1>${calendar ? (en ? 'Calendar' : 'Kalender') : (en ? 'My bookings' : 'Meine Buchungen')}</h1>
  ${result == null ? '' : '<p role="status">${escape(bookingMessage(result, en))}</p>'}
  ${calendar ? '<a class="button secondary" href="/api/calendar">${en ? 'Export ICS' : 'ICS exportieren'}</a>' : ''}
  ${bookings.isEmpty ? '<p>${calendar ? (en ? 'Your calendar has no bookings yet.' : 'Dein Kalender enthält noch keine Buchungen.') : (en ? 'You have not booked any rooms yet.' : 'Du hast noch keine Räume reserviert.')}</p>' : ''}
  ${bookings.map((booking) => '''<article class="card stack break"><h2>${escape(booking['roomName'] as String)}</h2>
    <p>${escape(booking['status'] as String)} · ${en ? 'Free' : 'Kostenlos'} · ${escape(booking['providerName'] as String)}</p>
    <dl><dt>${en ? 'Booking reference' : 'Buchungsnummer'}</dt><dd>${escape(booking['number'] as String)}</dd>
    <dt>${en ? 'Time (Europe/Berlin)' : 'Termin (Europe/Berlin)'}</dt><dd>${escape(booking['startLocal'] as String)} ${en ? 'to' : 'bis'} ${escape(booking['endLocal'] as String)}</dd>
    <dt>${en ? 'Location' : 'Ort'}</dt><dd>${escape(booking['location'] as String)}</dd>
    <dt>${en ? 'Participants' : 'Teilnehmende'}</dt><dd>${booking['attendees']}</dd>
    <dt>${en ? 'Access' : 'Zugang'}</dt><dd>${escape(booking['access'] as String)}</dd></dl>
    ${booking['status'] == 'CONFIRMED' && (booking['start'] as DateTime).isAfter(DateTime.now()) ? '''<form method="post" action="/dashboard/bookings/cancel">
      <input type="hidden" name="id" value="${booking['id']}"><button class="secondary">${en ? 'Cancel booking' : 'Reservierung stornieren'}</button>
    </form>''' : ''}
  </article>''').join()}
</div>''';

String partnerProfileForm(Map<String, dynamic>? profile) =>
    '''
<form method="post" action="/admin/partners/manage" class="stack">
  <input type="hidden" name="id" value="${escape(profile?['id'] as String? ?? '')}">
  <label>Partnername<input name="name" value="${escape(profile?['name'] as String? ?? '')}" minlength="2" maxlength="100" required></label>
  <label>Kurzbeschreibung<textarea name="description" minlength="5" maxlength="500" required>${escape(profile?['description'] as String? ?? '')}</textarea></label>
  <label>Website (optional)<input type="url" name="website" value="${escape(profile?['website'] as String? ?? '')}" maxlength="500"></label>
  <label>Reihenfolge<input type="number" name="sortOrder" min="1" max="1000" value="${profile?['sortOrder'] ?? 1000}" required></label>
  <small>Kleinere Zahlen erscheinen zuerst. Bei gleicher Zahl entscheidet der Name.</small>
  <button name="intent" value="save">${profile == null ? 'Partnerprofil anlegen' : 'Partnerprofil speichern'}</button>
</form>''';

String adminPartnerProfilesPage(
  List<Map<String, dynamic>> profiles,
  String? result,
) =>
    '''
<div class="stack narrow"><div class="cluster"><a href="/admin">Zur Verwaltung</a><a href="/partners">Öffentliche Partnerseite</a></div>
  <h1>Partnerprofile</h1>
  ${result == null ? '' : '<p role="status">${escape(switch (result) {
            'saved' => 'Änderung gespeichert.',
            'invalid' => 'Prüfe Name, Beschreibung, Reihenfolge und den HTTPS-Link.',
            _ => 'Dieses Partnerprofil ist nicht verfügbar.',
          })}</p>'}
  <section class="card stack"><h2>Partner hinzufügen</h2>${partnerProfileForm(null)}</section>
  ${profiles.map((profile) => '''<article class="card stack break"><h2>${escape(profile['name'] as String)}</h2>
    <p>${profile['published'] == true ? 'Veröffentlicht' : 'Entwurf'}${profile['hasLogo'] == true ? ' · Logo hinterlegt' : ''} · Reihenfolge ${profile['sortOrder']}</p>
    <details><summary>Partnerprofil bearbeiten</summary>${partnerProfileForm(profile)}
      <form method="post" action="/admin/partners/logo" enctype="multipart/form-data" class="stack">
        <input type="hidden" name="id" value="${escape(profile['id'] as String)}">
        <label>Logo (PNG, JPEG oder WebP bis 256 KB)<input type="file" name="logo" accept="image/png,image/jpeg,image/webp" required></label>
        <button>Logo hochladen</button>
      </form>
      ${profile['hasLogo'] == true ? '''<form method="post" action="/admin/partners/manage"><input type="hidden" name="id" value="${escape(profile['id'] as String)}"><button class="secondary" name="intent" value="removeLogo">Logo entfernen</button></form>''' : ''}
    </details>
    <form method="post" action="/admin/partners/manage"><input type="hidden" name="id" value="${escape(profile['id'] as String)}">
      <button class="${profile['published'] == true ? 'secondary' : ''}" name="intent" value="${profile['published'] == true ? 'unpublish' : 'publish'}">${profile['published'] == true ? 'Profil ausblenden' : 'Profil veröffentlichen'}</button>
    </form>
  </article>''').join()}
</div>''';
