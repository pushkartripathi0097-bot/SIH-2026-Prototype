import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'screens/admin_dashboard_page.dart';
import 'screens/documents_page.dart';
import 'screens/sign_in_screen.dart';
import 'services/auth_service.dart';
import 'services/eligibility_engine.dart';
import 'services/firestore_service.dart';
import 'services/notification_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var firebaseReady = false;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    firebaseReady = true;
  } catch (error) {
    debugPrint('Firebase is not configured yet: $error');
  }
  runApp(ScholarshipApp(firebaseReady: firebaseReady));
}

class ScholarshipApp extends StatefulWidget {
  const ScholarshipApp({super.key, this.firebaseReady = false});
  final bool firebaseReady;

  @override
  State<ScholarshipApp> createState() => _ScholarshipAppState();
}

class _ScholarshipAppState extends State<ScholarshipApp> {
  bool isHindi = false;
  bool isSignedIn = false;
  bool isAdmin = false;
  final Set<String> saved = {};
  final Map<String, ApplicationStatus> applicationStatuses = {};
  StudentProfile profile = const StudentProfile(
    name: 'Aarav Kumar',
    course: 'B.Tech, Computer Science',
    year: '2nd Year',
    state: 'Uttar Pradesh',
    category: 'General',
    gender: 'Male',
    marks: 82,
    annualIncome: '₹1,80,000 per year',
  );

  @override
  void initState() {
    super.initState();
    isSignedIn =
        widget.firebaseReady && AuthService.instance.currentUser != null;
  }

  Future<void> _onSignedIn(User user) async {
    Map<String, dynamic> data = {};
    try {
      await FirestoreService.instance.ensureStudent(user);
      final document =
          await FirestoreService.instance.students.doc(user.uid).get();
      data = document.data() ?? {};
    } catch (error) {
      debugPrint('Profile sync failed after sign-in: $error');
    }
    if (!mounted) return;
    setState(() {
      isSignedIn = true;
      isAdmin = data['role'] == 'admin';
      profile = StudentProfile(
        name: (data['name'] as String?) ?? user.displayName ?? 'Student',
        course: (data['course'] as String?) ?? profile.course,
        year: (data['year'] as String?) ?? profile.year,
        state: (data['state'] as String?) ?? profile.state,
        category: (data['category'] as String?) ?? 'General',
        gender: (data['gender'] as String?) ?? 'Prefer not to say',
        marks: (data['marks'] as num?)?.toDouble() ?? 0,
        annualIncome: (data['annualIncome'] as String?) ?? profile.annualIncome,
      );
    });
    try {
      await NotificationService.instance.initializeForUser(user.uid);
    } catch (error) {
      debugPrint('Notifications are unavailable: $error');
    }
  }

  void _saveProfile(StudentProfile value) {
    setState(() => profile = value);
    final user = AuthService.instance.currentUser;
    if (widget.firebaseReady && user != null) {
      FirestoreService.instance.updateStudentProfile(user.uid, {
        'name': value.name,
        'course': value.course,
        'year': value.year,
        'state': value.state,
        'annualIncome': value.annualIncome,
        'category': value.category,
        'gender': value.gender,
        'marks': value.marks,
      });
    }
  }

  void _toggleSavedScholarship(String scholarshipId) {
    setState(() {
      if (saved.contains(scholarshipId)) {
        saved.remove(scholarshipId);
        applicationStatuses.remove(scholarshipId);
      } else {
        saved.add(scholarshipId);
        applicationStatuses.putIfAbsent(
            scholarshipId, () => ApplicationStatus.saved);
      }
    });
    final user = AuthService.instance.currentUser;
    if (widget.firebaseReady && user != null && saved.contains(scholarshipId)) {
      FirestoreService.instance
          .createApplication(scholarshipId: scholarshipId, studentId: user.uid);
    }
  }

  void _updateApplicationStatus(
      String scholarshipId, ApplicationStatus status) {
    setState(() {
      saved.add(scholarshipId);
      applicationStatuses[scholarshipId] = status;
    });
    final user = AuthService.instance.currentUser;
    if (widget.firebaseReady && user != null) {
      FirestoreService.instance.updateApplicationStatus(
          scholarshipId: scholarshipId,
          studentId: user.uid,
          status: status.firestoreValue);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ScholarSetu',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xff075e54),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xfff7faf8),
      ),
      home: widget.firebaseReady && !isSignedIn
          ? SignInScreen(onSignedIn: _onSignedIn)
          : AppShell(
              isHindi: isHindi,
              onLanguageChanged: (value) => setState(() => isHindi = value),
              saved: saved,
              onSave: _toggleSavedScholarship,
              profile: profile,
              onProfileChanged: _saveProfile,
              isAdmin: isAdmin,
              firebaseReady: widget.firebaseReady,
              applicationStatuses: applicationStatuses,
              onApplicationStatusChanged: _updateApplicationStatus,
            ),
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.isHindi,
    required this.onLanguageChanged,
    required this.saved,
    required this.onSave,
    required this.profile,
    required this.onProfileChanged,
    required this.isAdmin,
    required this.firebaseReady,
    required this.applicationStatuses,
    required this.onApplicationStatusChanged,
  });

  final bool isHindi;
  final ValueChanged<bool> onLanguageChanged;
  final Set<String> saved;
  final ValueChanged<String> onSave;
  final StudentProfile profile;
  final ValueChanged<StudentProfile> onProfileChanged;
  final bool isAdmin;
  final bool firebaseReady;
  final Map<String, ApplicationStatus> applicationStatuses;
  final void Function(String, ApplicationStatus) onApplicationStatusChanged;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(
        isHindi: widget.isHindi,
        saved: widget.saved,
        onSave: widget.onSave,
        onViewAll: () => setState(() => selectedIndex = 1),
        profile: widget.profile,
      ),
      DiscoverPage(
          saved: widget.saved,
          onSave: widget.onSave,
          useCloud: widget.firebaseReady),
      SavedPage(
          saved: widget.saved,
          onSave: widget.onSave,
          statuses: widget.applicationStatuses,
          onStatusChanged: widget.onApplicationStatusChanged),
      ProfilePage(
          profile: widget.profile,
          onProfileChanged: widget.onProfileChanged,
          isAdmin: widget.isAdmin),
    ];
    final labels = widget.isHindi
        ? ['होम', 'खोजें', 'सेव किया', 'प्रोफाइल']
        : ['Home', 'Discover', 'Saved', 'Profile'];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Row(children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xffffa500),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.school_rounded, color: Colors.white),
          ),
          const SizedBox(width: 10),
          const Text('ScholarSetu',
              style: TextStyle(fontWeight: FontWeight.w800)),
        ]),
        actions: [
          Text(widget.isHindi ? 'हि' : 'EN',
              style: const TextStyle(fontWeight: FontWeight.bold)),
          Switch.adaptive(
              value: widget.isHindi, onChanged: widget.onLanguageChanged),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(child: pages[selectedIndex]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) => setState(() => selectedIndex = index),
        destinations: List.generate(
            4,
            (index) => NavigationDestination(
                  icon: Icon([
                    Icons.home_outlined,
                    Icons.explore_outlined,
                    Icons.bookmark_outline,
                    Icons.person_outline
                  ][index]),
                  selectedIcon: Icon([
                    Icons.home,
                    Icons.explore,
                    Icons.bookmark,
                    Icons.person
                  ][index]),
                  label: labels[index],
                )),
      ),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage(
      {super.key,
      required this.isHindi,
      required this.saved,
      required this.onSave,
      required this.onViewAll,
      required this.profile});
  final bool isHindi;
  final Set<String> saved;
  final ValueChanged<String> onSave;
  final VoidCallback onViewAll;
  final StudentProfile profile;

  @override
  Widget build(BuildContext context) {
    final t = isHindi;
    final matchedScholarships =
        EligibilityEngine.eligibleFor(profile, scholarships);
    return LayoutBuilder(builder: (context, constraints) {
      final horizontal = constraints.maxWidth > 760;
      return SingleChildScrollView(
        padding: EdgeInsets.symmetric(
            horizontal: horizontal ? 48 : 20, vertical: 16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _WelcomeCard(hindi: t, name: profile.name),
              const SizedBox(height: 24),
              Text(t ? 'आपके लिए मिलान' : 'Matched for you',
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(
                  t
                      ? 'आपकी प्रोफाइल के आधार पर योग्य योजनाएँ'
                      : 'Schemes you may be eligible for based on your profile.',
                  style: const TextStyle(color: Colors.black54)),
              const SizedBox(height: 16),
              Wrap(
                spacing: 16,
                runSpacing: 16,
                children: matchedScholarships
                    .take(3)
                    .map((match) => SizedBox(
                          width: horizontal ? 338 : constraints.maxWidth - 40,
                          child: ScholarshipCard(
                              item: match.scholarship,
                              saved: saved.contains(match.scholarship.id),
                              onSave: () => onSave(match.scholarship.id),
                              eligibility: match.result),
                        ))
                    .toList(),
              ),
              const SizedBox(height: 20),
              Center(
                  child: OutlinedButton.icon(
                      onPressed: onViewAll,
                      icon: const Icon(Icons.arrow_forward),
                      label: Text(t
                          ? 'सभी स्कॉलरशिप देखें'
                          : 'Explore all scholarships'))),
              const SizedBox(height: 26),
              Text(t ? 'जल्द आने वाली समय-सीमाएँ' : 'Deadlines coming up',
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              const _DeadlineRow(
                  days: '04',
                  title: 'National Scholarship Portal',
                  subtitle: 'Post Matric Scholarship'),
              const _DeadlineRow(
                  days: '12',
                  title: 'AICTE Pragati Scholarship',
                  subtitle: 'For girl students in technical education'),
              const SizedBox(height: 24),
            ]),
          ),
        ),
      );
    });
  }
}

class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard({required this.hindi, required this.name});
  final bool hindi;
  final String name;
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
              colors: [Color(0xff075e54), Color(0xff128c7e)]),
        ),
        child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 20,
            runSpacing: 16,
            children: [
              const CircleAvatar(
                  radius: 32,
                  backgroundColor: Color(0xffffc857),
                  child: Icon(Icons.waving_hand_rounded,
                      color: Colors.white, size: 34)),
              Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(hindi ? 'नमस्ते, $name! 👋' : 'Hello, $name! 👋',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(
                        hindi
                            ? 'आपके लिए 12 नई स्कॉलरशिप उपलब्ध हैं।'
                            : '12 new scholarships are waiting for you.',
                        style: const TextStyle(
                            color: Color(0xffdcf8c6), fontSize: 15)),
                  ]),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xff075e54)),
                onPressed: () => showDialog(
                    context: context,
                    builder: (_) => const EligibilityDialog()),
                icon: const Icon(Icons.auto_awesome),
                label: Text(hindi ? 'योग्यता जाँचें' : 'Check eligibility'),
              ),
            ]),
      );
}

class DiscoverPage extends StatefulWidget {
  const DiscoverPage(
      {super.key,
      required this.saved,
      required this.onSave,
      required this.useCloud});
  final Set<String> saved;
  final ValueChanged<String> onSave;
  final bool useCloud;
  @override
  State<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends State<DiscoverPage> {
  String query = '';
  String category = 'All';
  @override
  Widget build(BuildContext context) {
    final matches = scholarships
        .where((s) =>
            (category == 'All' || s.category == category) &&
            ('${s.title} ${s.provider} ${s.category}')
                .toLowerCase()
                .contains(query.toLowerCase()))
        .toList();
    return LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                  horizontal: constraints.maxWidth > 760 ? 48 : 20,
                  vertical: 18),
              child: Center(
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1100),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Find scholarships',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall
                                    ?.copyWith(fontWeight: FontWeight.w800)),
                            const SizedBox(height: 14),
                            TextField(
                                onChanged: (v) => setState(() => query = v),
                                decoration: InputDecoration(
                                    hintText:
                                        'Search by scheme, course or provider',
                                    prefixIcon: const Icon(Icons.search),
                                    filled: true,
                                    fillColor: Colors.white,
                                    border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(14),
                                        borderSide: BorderSide.none))),
                            const SizedBox(height: 12),
                            SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                    children: [
                                  'All',
                                  'Merit',
                                  'Girls',
                                  'Minority',
                                  'STEM'
                                ]
                                        .map((e) => Padding(
                                            padding:
                                                const EdgeInsets.only(right: 8),
                                            child: ChoiceChip(
                                                label: Text(e),
                                                selected: category == e,
                                                onSelected: (_) => setState(
                                                    () => category = e))))
                                        .toList())),
                            const SizedBox(height: 18),
                            Text('${matches.length} scholarships found',
                                style: const TextStyle(color: Colors.black54)),
                            const SizedBox(height: 12),
                            Wrap(
                                spacing: 16,
                                runSpacing: 16,
                                children: matches
                                    .map((item) => SizedBox(
                                        width: constraints.maxWidth > 760
                                            ? 338
                                            : constraints.maxWidth - 40,
                                        child: ScholarshipCard(
                                            item: item,
                                            saved:
                                                widget.saved.contains(item.id),
                                            onSave: () =>
                                                widget.onSave(item.id))))
                                    .toList()),
                            if (widget.useCloud)
                              StreamBuilder(
                                stream: FirestoreService.instance
                                    .activeScholarships(),
                                builder: (context, snapshot) {
                                  final docs = snapshot.data?.docs ?? [];
                                  if (!snapshot.hasData || docs.isEmpty) {
                                    return const SizedBox.shrink();
                                  }
                                  final liveSchemes = docs
                                      .map((doc) => Scholarship.fromFirestore(
                                          doc.id, doc.data()))
                                      .toList();
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 30),
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Text('Live scholarships',
                                              style: TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 18)),
                                          const SizedBox(height: 8),
                                          Wrap(
                                              spacing: 16,
                                              runSpacing: 16,
                                              children: liveSchemes
                                                  .map((item) => SizedBox(
                                                      width: constraints
                                                                  .maxWidth >
                                                              760
                                                          ? 338
                                                          : constraints
                                                                  .maxWidth -
                                                              40,
                                                      child: ScholarshipCard(
                                                          item: item,
                                                          saved: widget.saved
                                                              .contains(
                                                                  item.id),
                                                          onSave: () =>
                                                              widget.onSave(
                                                                  item.id))))
                                                  .toList()),
                                        ]),
                                  );
                                },
                              ),
                          ]))),
            ));
  }
}

class SavedPage extends StatelessWidget {
  const SavedPage(
      {super.key,
      required this.saved,
      required this.onSave,
      required this.statuses,
      required this.onStatusChanged});
  final Set<String> saved;
  final ValueChanged<String> onSave;
  final Map<String, ApplicationStatus> statuses;
  final void Function(String, ApplicationStatus) onStatusChanged;
  @override
  Widget build(BuildContext context) {
    final selected = scholarships.where((s) => saved.contains(s.id)).toList();
    return Padding(
      padding: const EdgeInsets.all(20),
      child: selected.isEmpty
          ? const Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.bookmark_add_outlined,
                  size: 60, color: Colors.black38),
              SizedBox(height: 12),
              Text('No saved scholarships yet'),
              Text('Tap the bookmark icon to save a scheme.',
                  style: TextStyle(color: Colors.black54))
            ]))
          : ListView(children: [
              Text('Application tracker',
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              ...selected.map((s) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: ApplicationTrackerCard(
                      scholarship: s,
                      status: statuses[s.id] ?? ApplicationStatus.saved,
                      onStatusChanged: (status) =>
                          onStatusChanged(s.id, status),
                      onRemove: () => onSave(s.id))))
            ]),
    );
  }
}

enum ApplicationStatus { saved, documentsReady, applied, approved, rejected }

extension ApplicationStatusDetails on ApplicationStatus {
  String get label => switch (this) {
        ApplicationStatus.saved => 'Saved',
        ApplicationStatus.documentsReady => 'Documents Ready',
        ApplicationStatus.applied => 'Applied',
        ApplicationStatus.approved => 'Approved',
        ApplicationStatus.rejected => 'Rejected',
      };

  String get firestoreValue => switch (this) {
        ApplicationStatus.saved => 'saved',
        ApplicationStatus.documentsReady => 'documents_ready',
        ApplicationStatus.applied => 'applied',
        ApplicationStatus.approved => 'approved',
        ApplicationStatus.rejected => 'rejected',
      };

  Color get color => switch (this) {
        ApplicationStatus.saved => const Color(0xff607d8b),
        ApplicationStatus.documentsReady => const Color(0xffff9800),
        ApplicationStatus.applied => const Color(0xff1565c0),
        ApplicationStatus.approved => const Color(0xff2e7d32),
        ApplicationStatus.rejected => const Color(0xffc62828),
      };
}

class ApplicationTrackerCard extends StatelessWidget {
  const ApplicationTrackerCard(
      {super.key,
      required this.scholarship,
      required this.status,
      required this.onStatusChanged,
      required this.onRemove});
  final Scholarship scholarship;
  final ApplicationStatus status;
  final ValueChanged<ApplicationStatus> onStatusChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                  child: Text(scholarship.title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 16))),
              IconButton(
                  onPressed: onRemove,
                  icon: const Icon(Icons.bookmark_remove_outlined)),
            ]),
            Text(scholarship.provider,
                style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 14),
            Wrap(
                spacing: 7,
                runSpacing: 7,
                children: ApplicationStatus.values.map((step) {
                  final current = step == status;
                  return ChoiceChip(
                      label: Text(step.label),
                      selected: current,
                      selectedColor: step.color.withValues(alpha: .18),
                      onSelected: (_) => onStatusChanged(step));
                }).toList()),
            const SizedBox(height: 12),
            Row(children: [
              Icon(Icons.info_outline, size: 17, color: status.color),
              const SizedBox(width: 6),
              Expanded(
                  child: Text(_message(status),
                      style: TextStyle(
                          color: status.color, fontWeight: FontWeight.w600))),
            ]),
          ]),
        ),
      );

  String _message(ApplicationStatus value) => switch (value) {
        ApplicationStatus.saved =>
          'Keep your documents ready before the deadline.',
        ApplicationStatus.documentsReady =>
          'Documents ready — you can now submit the application.',
        ApplicationStatus.applied =>
          'Application submitted. Track portal updates here.',
        ApplicationStatus.approved =>
          'Congratulations! Your scholarship was approved.',
        ApplicationStatus.rejected =>
          'Application was not approved. Check the provider feedback.',
      };
}

class ProfilePage extends StatelessWidget {
  const ProfilePage(
      {super.key,
      required this.profile,
      required this.onProfileChanged,
      required this.isAdmin});
  final StudentProfile profile;
  final ValueChanged<StudentProfile> onProfileChanged;
  final bool isAdmin;
  @override
  Widget build(BuildContext context) =>
      ListView(padding: const EdgeInsets.all(20), children: [
        Row(children: [
          const CircleAvatar(radius: 30, child: Icon(Icons.person, size: 34)),
          const SizedBox(width: 14),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(profile.name,
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800)),
                Text('${profile.course} • ${profile.year} • ${profile.state}')
              ]))
        ]),
        const SizedBox(height: 14),
        SizedBox(
            child: OutlinedButton.icon(
                onPressed: () async {
                  final updated = await showDialog<StudentProfile>(
                      context: context,
                      builder: (_) => EditProfileDialog(profile: profile));
                  if (updated != null) onProfileChanged(updated);
                },
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit profile'))),
        if (AuthService.instance.currentUser != null) ...[
          const SizedBox(height: 10),
          SizedBox(
              child: OutlinedButton.icon(
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => DocumentsPage(
                              userId: AuthService.instance.currentUser!.uid))),
                  icon: const Icon(Icons.folder_shared_outlined),
                  label: const Text('Upload & verify documents'))),
        ],
        const SizedBox(height: 28),
        if (isAdmin) ...[
          FilledButton.icon(
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const AdminDashboardPage())),
            icon: const Icon(Icons.admin_panel_settings_outlined),
            label: const Text('Open admin scholarship panel'),
          ),
          const SizedBox(height: 12),
        ],
        _ProfileTile(
            icon: Icons.school_outlined,
            title: 'Education details',
            subtitle: '${profile.course} • ${profile.year}'),
        _ProfileTile(
            icon: Icons.account_balance_outlined,
            title: 'Family income',
            subtitle: profile.annualIncome),
        _ProfileTile(
            icon: Icons.location_on_outlined,
            title: 'Domicile',
            subtitle: profile.state),
        _ProfileTile(
            icon: Icons.badge_outlined,
            title: 'Eligibility details',
            subtitle:
                '${profile.category} • ${profile.gender} • ${profile.marks.toStringAsFixed(1)}% marks'),
        const _ProfileTile(
            icon: Icons.notifications_none,
            title: 'Deadline reminders',
            subtitle: 'Enabled'),
      ]);
}

class _ProfileTile extends StatelessWidget {
  const _ProfileTile(
      {required this.icon, required this.title, required this.subtitle});
  final IconData icon;
  final String title;
  final String subtitle;
  @override
  Widget build(BuildContext context) => Card(
      child: ListTile(
          leading: Icon(icon, color: const Color(0xff075e54)),
          title: Text(title),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right)));
}

class EditProfileDialog extends StatefulWidget {
  const EditProfileDialog({super.key, required this.profile});
  final StudentProfile profile;

  @override
  State<EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<EditProfileDialog> {
  late final TextEditingController name;
  late final TextEditingController course;
  late final TextEditingController year;
  late final TextEditingController state;
  late final TextEditingController category;
  late final TextEditingController gender;
  late final TextEditingController marks;
  late final TextEditingController income;

  @override
  void initState() {
    super.initState();
    name = TextEditingController(text: widget.profile.name);
    course = TextEditingController(text: widget.profile.course);
    year = TextEditingController(text: widget.profile.year);
    state = TextEditingController(text: widget.profile.state);
    category = TextEditingController(text: widget.profile.category);
    gender = TextEditingController(text: widget.profile.gender);
    marks = TextEditingController(text: widget.profile.marks.toString());
    income = TextEditingController(text: widget.profile.annualIncome);
  }

  @override
  void dispose() {
    name.dispose();
    course.dispose();
    year.dispose();
    state.dispose();
    category.dispose();
    gender.dispose();
    marks.dispose();
    income.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Update your profile'),
        content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Full name')),
          TextField(
              controller: course,
              decoration: const InputDecoration(labelText: 'Course')),
          TextField(
              controller: year,
              decoration: const InputDecoration(labelText: 'Study year')),
          TextField(
              controller: state,
              decoration: const InputDecoration(labelText: 'State / domicile')),
          TextField(
              controller: category,
              decoration: const InputDecoration(
                  labelText: 'Category', hintText: 'General / OBC / SC / ST')),
          TextField(
              controller: gender,
              decoration: const InputDecoration(labelText: 'Gender')),
          TextField(
              controller: marks,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Latest marks (%)')),
          TextField(
              controller: income,
              keyboardType: TextInputType.number,
              decoration:
                  const InputDecoration(labelText: 'Annual family income')),
        ])),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(
                  context,
                  StudentProfile(
                      name: name.text.trim().isEmpty
                          ? 'Student'
                          : name.text.trim(),
                      course: course.text.trim(),
                      year: year.text.trim(),
                      state: state.text.trim(),
                      category: category.text.trim().isEmpty
                          ? 'General'
                          : category.text.trim(),
                      gender: gender.text.trim().isEmpty
                          ? 'Prefer not to say'
                          : gender.text.trim(),
                      marks: double.tryParse(marks.text.trim()) ?? 0,
                      annualIncome: income.text.trim())),
              child: const Text('Save changes')),
        ],
      );
}

class ScholarshipCard extends StatelessWidget {
  const ScholarshipCard(
      {super.key,
      required this.item,
      required this.saved,
      required this.onSave,
      this.eligibility});
  final Scholarship item;
  final bool saved;
  final VoidCallback onSave;
  final EligibilityResult? eligibility;
  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xffe7eeeb))),
        child: Padding(
            padding: const EdgeInsets.all(16),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        color: item.color.withValues(alpha: .13),
                        borderRadius: BorderRadius.circular(12)),
                    child: Icon(item.icon, color: item.color)),
                const SizedBox(width: 10),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(item.title,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 16)),
                      const SizedBox(height: 2),
                      Text(item.provider,
                          style: const TextStyle(
                              color: Colors.black54, fontSize: 12))
                    ])),
                IconButton(
                    tooltip: saved ? 'Remove from saved' : 'Save scholarship',
                    onPressed: onSave,
                    icon: Icon(saved ? Icons.bookmark : Icons.bookmark_outline,
                        color: saved ? const Color(0xffff9800) : null)),
              ]),
              if (eligibility != null) ...[
                const SizedBox(height: 8),
                Chip(
                  avatar: const Icon(Icons.verified_rounded,
                      size: 16, color: Color(0xff075e54)),
                  label: Text('${eligibility!.score}% eligibility match'),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: const Color(0xffe6f4ea),
                ),
              ],
              const SizedBox(height: 15),
              Wrap(
                spacing: 16,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 270,
                    child: Row(children: [
                      const Icon(Icons.currency_rupee,
                          size: 17, color: Color(0xff075e54)),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text('${item.amount} support',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ]),
                  ),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.calendar_today_outlined,
                        size: 15, color: Colors.black45),
                    const SizedBox(width: 4),
                    Text(item.deadline,
                        style: const TextStyle(
                            fontSize: 12, color: Colors.black54)),
                  ]),
                ],
              ),
              const SizedBox(height: 13),
              Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: item.tags
                      .map((tag) => Chip(
                          label:
                              Text(tag, style: const TextStyle(fontSize: 11)),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero))
                      .toList()),
              const SizedBox(height: 12),
              SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                      onPressed: () => showDialog(
                          context: context,
                          builder: (_) => ApplicationDialog(item: item)),
                      child: const Text('View & apply'))),
            ])),
      );
}

class _DeadlineRow extends StatelessWidget {
  const _DeadlineRow(
      {required this.days, required this.title, required this.subtitle});
  final String days;
  final String title;
  final String subtitle;
  @override
  Widget build(BuildContext context) => Card(
      elevation: 0,
      child: ListTile(
          leading: Container(
              width: 45,
              height: 45,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: const Color(0xfffff3d6),
                  borderRadius: BorderRadius.circular(12)),
              child: Text(days,
                  style: const TextStyle(
                      color: Color(0xffc17800),
                      fontWeight: FontWeight.w800,
                      fontSize: 17))),
          title:
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right)));
}

class EligibilityDialog extends StatelessWidget {
  const EligibilityDialog({super.key});
  @override
  Widget build(BuildContext context) => AlertDialog(
        icon: const Icon(Icons.verified_rounded,
            color: Color(0xff075e54), size: 42),
        title: const Text('Great match!'),
        content: const Text(
            'Based on your B.Tech course, Uttar Pradesh domicile and family income, you are likely eligible for 12 scholarships. Complete your profile to get precise results.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Later')),
          FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Complete profile'))
        ],
      );
}

class ApplicationDialog extends StatelessWidget {
  const ApplicationDialog({super.key, required this.item});
  final Scholarship item;
  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(item.title),
        content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Apply before ${item.deadline}.',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              const Text('Keep these ready:'),
              const SizedBox(height: 6),
              const Text(
                  '• Aadhaar / identity proof\n• Previous marksheet\n• Income certificate\n• Bank passbook'),
            ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close')),
          FilledButton.icon(
              onPressed: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('Application checklist added!')));
              },
              icon: const Icon(Icons.check),
              label: const Text('Start application'))
        ],
      );
}

class StudentProfile {
  const StudentProfile({
    required this.name,
    required this.course,
    required this.year,
    required this.state,
    required this.category,
    required this.gender,
    required this.marks,
    required this.annualIncome,
  });

  final String name;
  final String course;
  final String year;
  final String state;
  final String category;
  final String gender;
  final double marks;
  final String annualIncome;
}

class Scholarship {
  const Scholarship(
      {required this.id,
      required this.title,
      required this.provider,
      required this.amount,
      required this.deadline,
      required this.category,
      required this.tags,
      required this.icon,
      required this.color,
      this.eligibleCourses = const [],
      this.eligibleCategories = const [],
      this.eligibleStates = const [],
      this.eligibleGenders = const [],
      this.maxAnnualIncome,
      this.minimumMarks});

  factory Scholarship.fromFirestore(String id, Map<String, dynamic> data) {
    final category = data['category'] as String? ?? 'Merit';
    return Scholarship(
      id: id,
      title: data['title'] as String? ?? 'Untitled scholarship',
      provider: data['provider'] as String? ?? 'ScholarSetu partner',
      amount: data['amount'] as String? ?? 'Amount not specified',
      deadline: data['deadline'] as String? ?? 'Check provider website',
      category: category,
      tags: List<String>.from(data['tags'] as List? ?? [category]),
      icon: Icons.account_balance_outlined,
      color: const Color(0xff075e54),
      eligibleCourses:
          List<String>.from(data['eligibleCourses'] as List? ?? []),
      eligibleCategories:
          List<String>.from(data['eligibleCategories'] as List? ?? []),
      eligibleStates: List<String>.from(data['eligibleStates'] as List? ?? []),
      eligibleGenders:
          List<String>.from(data['eligibleGenders'] as List? ?? []),
      maxAnnualIncome: (data['maxAnnualIncome'] as num?)?.toInt(),
      minimumMarks: (data['minimumMarks'] as num?)?.toDouble(),
    );
  }
  final String id, title, provider, amount, deadline, category;
  final List<String> tags;
  final IconData icon;
  final Color color;
  final List<String> eligibleCourses;
  final List<String> eligibleCategories;
  final List<String> eligibleStates;
  final List<String> eligibleGenders;
  final int? maxAnnualIncome;
  final double? minimumMarks;
}

const scholarships = [
  Scholarship(
      id: 'nsp',
      title: 'Central Sector Scholarship',
      provider: 'National Scholarship Portal',
      amount: '₹12,000/year',
      deadline: '30 Sep',
      category: 'Merit',
      tags: ['UG', 'Merit', 'All India'],
      icon: Icons.account_balance,
      color: Color(0xff4b5ecf),
      eligibleCourses: ['B.Tech', 'B.Sc', 'BA'],
      maxAnnualIncome: 800000,
      minimumMarks: 80),
  Scholarship(
      id: 'pragati',
      title: 'AICTE Pragati Scholarship',
      provider: 'All India Council for Technical Education',
      amount: '₹50,000/year',
      deadline: '12 Oct',
      category: 'Girls',
      tags: ['Girls', 'Technical', 'UG'],
      icon: Icons.engineering,
      color: Color(0xffe05b40),
      eligibleCourses: ['B.Tech'],
      eligibleGenders: ['Female'],
      maxAnnualIncome: 800000,
      minimumMarks: 60),
  Scholarship(
      id: 'inspire',
      title: 'INSPIRE SHE Scholarship',
      provider: 'Department of Science & Technology',
      amount: '₹80,000/year',
      deadline: '31 Oct',
      category: 'STEM',
      tags: ['Science', 'Merit', 'UG'],
      icon: Icons.science,
      color: Color(0xff178f73),
      eligibleCourses: ['B.Tech', 'B.Sc'],
      minimumMarks: 75),
  Scholarship(
      id: 'maulana',
      title: 'Maulana Azad National Fellowship',
      provider: 'Ministry of Minority Affairs',
      amount: '₹31,000/month',
      deadline: '15 Nov',
      category: 'Minority',
      tags: ['Minority', 'PG', 'Research'],
      icon: Icons.menu_book,
      color: Color(0xff9b59b6),
      eligibleCategories: ['Minority'],
      minimumMarks: 55),
  Scholarship(
      id: 'up',
      title: 'UP Post Matric Scholarship',
      provider: 'Government of Uttar Pradesh',
      amount: 'Up to ₹25,000',
      deadline: '20 Oct',
      category: 'Merit',
      tags: ['Uttar Pradesh', 'UG', 'Income based'],
      icon: Icons.location_city,
      color: Color(0xffff8b36),
      eligibleStates: ['Uttar Pradesh'],
      eligibleCategories: ['General', 'OBC', 'SC', 'ST'],
      maxAnnualIncome: 250000,
      minimumMarks: 50),
];
