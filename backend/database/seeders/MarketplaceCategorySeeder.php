<?php

declare(strict_types=1);

namespace Database\Seeders;

use App\Models\Category;
use Illuminate\Database\Seeder;

/**
 * Seeds the AurexSafe specialised marketplace taxonomy:
 *   3 sections -> 28 categories -> their detail levels.
 *
 * Idempotent: keyed on (parent, name) so re-running never duplicates rows.
 * The structure is data only — the backend and Flutter read it dynamically,
 * so admins can add, rename, reorder or disable any node at any time.
 */
class MarketplaceCategorySeeder extends Seeder
{
    public function run(): void
    {
        $taxonomy = [
            // ------------------------------------------------------------------
            'cyber' => [
                'name' => 'الأمن السيبراني',
                'name_en' => 'Cybersecurity',
                'icon' => 'shield_cyber',
                'description' => 'حلول الحماية الرقمية، مكافحة التهديدات، إدارة الهوية، وحماية البيانات والبنى التحتية.',
                'description_en' => 'Digital protection, threat defence, identity management, and data & infrastructure security.',
                'categories' => [
                    'network_firewall' => [
                        'name' => 'أمن الشبكات والجدران النارية',
                        'name_en' => 'Network & Firewall Security',
                        'icon' => 'router_firewall',
                        'description' => 'أجهزة وأنظمة حماية الشبكات المؤسسية والجدران النارية ومراقبة حركة البيانات.',
                        'description_en' => 'Enterprise network protection, firewall appliances, and traffic monitoring.',
                        'details' => [
                            ['أجهزة Firewall', 'Firewall appliances'],
                            ['أنظمة IDS/IPS', 'IDS/IPS systems'],
                            ['حماية الشبكات الداخلية', 'Internal network protection'],
                            ['أجهزة حماية الشبكات', 'Network security appliances'],
                            ['أنظمة VPN', 'VPN systems'],
                            ['مراقبة حركة الشبكات', 'Network traffic monitoring'],
                        ],
                    ],
                    'endpoint' => [
                        'name' => 'حماية الأجهزة والأنظمة',
                        'name_en' => 'Endpoint Security',
                        'icon' => 'computer',
                        'description' => 'حماية الأجهزة الطرفية والخوادم من البرمجيات الخبيثة والتهديدات المتقدمة.',
                        'description_en' => 'Endpoint and server protection against malware and advanced threats.',
                        'details' => [
                            ['مكافحة الفيروسات', 'Antivirus'],
                            ['حماية الكمبيوتر', 'PC protection'],
                            ['حماية الأجهزة المحمولة', 'Mobile device protection'],
                            ['EDR وXDR', 'EDR and XDR'],
                            ['حماية الخوادم', 'Server protection'],
                            ['إدارة الأجهزة الطرفية', 'Endpoint management'],
                        ],
                    ],
                    'cloud' => [
                        'name' => 'أمن الحوسبة السحابية',
                        'name_en' => 'Cloud Security',
                        'icon' => 'cloud_lock',
                        'description' => 'حماية البنية السحابية، الخوادم السحابية، الصلاحيات والبيانات في البيئات السحابية.',
                        'description_en' => 'Cloud infrastructure, server, access and data protection.',
                        'details' => [
                            ['حماية البنية السحابية', 'Cloud infrastructure protection'],
                            ['أمن الخوادم السحابية', 'Cloud server security'],
                            ['إدارة الصلاحيات', 'Access management'],
                            ['حماية البيانات السحابية', 'Cloud data protection'],
                            ['مراقبة البيئات السحابية', 'Cloud environment monitoring'],
                        ],
                    ],
                    'iam' => [
                        'name' => 'إدارة الهوية والتحكم بالوصول',
                        'name_en' => 'Identity & Access Management',
                        'icon' => 'fingerprint',
                        'description' => 'إدارة الهوية، المصادقة متعددة العوامل، الوصول الموحد والصلاحيات الحساسة.',
                        'description_en' => 'Identity, multi-factor authentication, single sign-on and privileged access.',
                        'details' => [
                            ['IAM', 'IAM'],
                            ['MFA', 'MFA'],
                            ['إدارة الحسابات والصلاحيات', 'Account & access management'],
                            ['SSO', 'SSO'],
                            ['PAM', 'PAM'],
                        ],
                    ],
                    'data_protection' => [
                        'name' => 'حماية البيانات والتشفير',
                        'name_en' => 'Data Protection & Encryption',
                        'icon' => 'lock',
                        'description' => 'تشفير البيانات، منع فقدان البيانات، إدارة مفاتيح التشفير وحماية قواعد البيانات.',
                        'description_en' => 'Encryption, data loss prevention, key management and database protection.',
                        'details' => [
                            ['تشفير البيانات', 'Data encryption'],
                            ['DLP', 'DLP'],
                            ['إدارة مفاتيح التشفير', 'Encryption key management'],
                            ['حماية قواعد البيانات', 'Database protection'],
                            ['تصنيف البيانات', 'Data classification'],
                            ['الخصوصية وحماية المعلومات', 'Privacy & information protection'],
                        ],
                    ],
                    'soc' => [
                        'name' => 'مراقبة التهديدات ومراكز العمليات الأمنية',
                        'name_en' => 'Threat Monitoring & SOC',
                        'icon' => 'monitor_heart',
                        'description' => 'مجمعات أمن المعلومات، أتمتة الاستجابة، استخبارات التهديدات والمراقبة المستمرة.',
                        'description_en' => 'SIEM, SOAR, threat intelligence and continuous security monitoring.',
                        'details' => [
                            ['SIEM', 'SIEM'],
                            ['SOAR', 'SOAR'],
                            ['مراقبة التهديدات', 'Threat monitoring'],
                            ['استخبارات التهديدات', 'Threat intelligence'],
                            ['خدمات SOC', 'SOC services'],
                            ['المراقبة الأمنية المستمرة', 'Continuous security monitoring'],
                        ],
                    ],
                    'pentest' => [
                        'name' => 'اختبار الاختراق وتقييم الثغرات',
                        'name_en' => 'Penetration Testing & Vulnerability Assessment',
                        'icon' => 'bug_report',
                        'description' => 'اختبار الاختراق، فحص الثغرات، تقييم البنية التحتية والتدقيق الأمني.',
                        'description_en' => 'Penetration testing, vulnerability scanning, infrastructure assessment and security audits.',
                        'details' => [
                            ['اختبار اختراق الشبكات', 'Network penetration testing'],
                            ['اختبار اختراق المواقع والتطبيقات', 'Web & app penetration testing'],
                            ['فحص الثغرات', 'Vulnerability scanning'],
                            ['تقييم البنية التحتية', 'Infrastructure assessment'],
                            ['اختبار الشبكات اللاسلكية', 'Wireless network testing'],
                            ['التدقيق الأمني', 'Security audit'],
                        ],
                    ],
                    'incident' => [
                        'name' => 'الاستجابة للحوادث والتحقيق الجنائي الرقمي',
                        'name_en' => 'Incident Response & Digital Forensics',
                        'icon' => 'emergency_alert',
                        'description' => 'الاستجابة للحوادث، التحليل الجنائي الرقمي، تحليل البرمجيات الخبيثة واستعادة الأنظمة.',
                        'description_en' => 'Incident response, digital forensics, malware analysis and system recovery.',
                        'details' => [
                            ['الاستجابة للحوادث', 'Incident response'],
                            ['التحليل الجنائي الرقمي', 'Digital forensics'],
                            ['تحليل البرمجيات الخبيثة', 'Malware analysis'],
                            ['تتبع الهجمات', 'Attack tracing'],
                            ['استعادة الأنظمة', 'System recovery'],
                        ],
                    ],
                    'grc' => [
                        'name' => 'الحوكمة والمخاطر والامتثال',
                        'name_en' => 'Governance, Risk & Compliance',
                        'icon' => 'balance',
                        'description' => 'تقييم المخاطر، السياسات الأمنية، الامتثال للمعايير والتدقيق والحوكمة.',
                        'description_en' => 'Risk assessment, security policies, standards compliance, audit and governance.',
                        'details' => [
                            ['تقييم المخاطر', 'Risk assessment'],
                            ['السياسات الأمنية', 'Security policies'],
                            ['ISO 27001', 'ISO 27001'],
                            ['ISO 22301', 'ISO 22301'],
                            ['الامتثال للمعايير', 'Standards compliance'],
                            ['التدقيق والحوكمة', 'Audit & governance'],
                        ],
                    ],
                    'email' => [
                        'name' => 'أمن البريد الإلكتروني والتصيد',
                        'name_en' => 'Email & Phishing Security',
                        'icon' => 'mail',
                        'description' => 'حماية البريد، مكافحة التصيد والاحتيال وحماية نطاقات البريد.',
                        'description_en' => 'Mail protection, anti-phishing, anti-fraud and domain security.',
                        'details' => [
                            ['حماية البريد', 'Mail protection'],
                            ['مكافحة التصيد', 'Anti-phishing'],
                            ['مكافحة الاحتيال', 'Anti-fraud'],
                            ['حماية نطاقات البريد', 'Mail domain protection'],
                            ['مكافحة انتحال الهوية', 'Anti-spoofing'],
                        ],
                    ],
                    'app_security' => [
                        'name' => 'أمن التطبيقات والمواقع',
                        'name_en' => 'Application & Web Security',
                        'icon' => 'code',
                        'description' => 'حماية تطبيقات الويب، واجهات API، اختبار أمان التطبيقات وأمن دورة التطوير.',
                        'description_en' => 'Web app protection, API security, app security testing and SDLC security.',
                        'details' => [
                            ['حماية تطبيقات الويب', 'Web application protection'],
                            ['حماية API', 'API protection'],
                            ['WAF', 'WAF'],
                            ['اختبار أمان التطبيقات', 'App security testing'],
                            ['أمن دورة تطوير البرمجيات', 'Secure SDLC'],
                            ['حماية تطبيقات الهواتف', 'Mobile app protection'],
                        ],
                    ],
                    'training' => [
                        'name' => 'التوعية والتدريب السيبراني',
                        'name_en' => 'Cyber Awareness & Training',
                        'icon' => 'school',
                        'description' => 'التدريب السيبراني، محاكاة التصيد، التوعية الأمنية والدورات والشهادات.',
                        'description_en' => 'Cyber training, phishing simulation, awareness and certification courses.',
                        'details' => [
                            ['التدريب السيبراني', 'Cyber training'],
                            ['محاكاة التصيد', 'Phishing simulation'],
                            ['التوعية الأمنية', 'Security awareness'],
                            ['تدريب الموظفين', 'Employee training'],
                            ['الدورات والشهادات', 'Courses & certifications'],
                        ],
                    ],
                    'backup' => [
                        'name' => 'النسخ الاحتياطي والتعافي من الكوارث',
                        'name_en' => 'Backup & Disaster Recovery',
                        'icon' => 'backup',
                        'description' => 'النسخ الاحتياطي، استعادة البيانات، التعافي من الكوارث واستمرارية الأعمال.',
                        'description_en' => 'Backup, data recovery, disaster recovery and business continuity.',
                        'details' => [
                            ['النسخ الاحتياطي', 'Backup'],
                            ['استعادة البيانات', 'Data recovery'],
                            ['DR', 'DR'],
                            ['استمرارية الأعمال', 'Business continuity'],
                            ['التخزين الآمن', 'Secure storage'],
                        ],
                    ],
                    'ics' => [
                        'name' => 'أمن الأنظمة الصناعية وإنترنت الأشياء',
                        'name_en' => 'Industrial & IoT Security',
                        'icon' => 'memory',
                        'description' => 'أمن الأنظمة الصناعية، SCADA، ICS، إنترنت الأشياء والأنظمة التشغيلية.',
                        'description_en' => 'Industrial control, SCADA, ICS, IoT and operational technology security.',
                        'details' => [
                            ['SCADA', 'SCADA'],
                            ['ICS', 'ICS'],
                            ['IoT', 'IoT'],
                            ['OT', 'OT'],
                            ['مراقبة الأنظمة الصناعية', 'Industrial system monitoring'],
                        ],
                    ],
                ],
            ],

            // ------------------------------------------------------------------
            'physical' => [
                'name' => 'الأمن المادي',
                'name_en' => 'Physical Security',
                'icon' => 'videocam',
                'description' => 'أنظمة المراقبة، التحكم بالدخول، الإنذار، حماية المنشآت والحراسة الأمنية المتخصصة.',
                'description_en' => 'Surveillance, access control, alarms, facility protection and professional guarding.',
                'categories' => [
                    'cctv' => [
                        'name' => 'كاميرات المراقبة وأنظمة CCTV',
                        'name_en' => 'CCTV & Surveillance Systems',
                        'icon' => 'videocam',
                        'description' => 'كاميرات IP، حرارية، رؤية ليلية، أجهزة تسجيل NVR/DVR وتحليل الفيديو.',
                        'description_en' => 'IP and thermal cameras, night vision, NVR/DVR and video analytics.',
                        'details' => [
                            ['كاميرات IP', 'IP cameras'],
                            ['كاميرات داخلية وخارجية', 'Indoor & outdoor cameras'],
                            ['كاميرات حرارية', 'Thermal cameras'],
                            ['الرؤية الليلية', 'Night vision'],
                            ['NVR وDVR', 'NVR and DVR'],
                            ['الملحقات', 'Accessories'],
                            ['تحليل الفيديو والذكاء الاصطناعي', 'Video & AI analytics'],
                        ],
                    ],
                    'access' => [
                        'name' => 'أنظمة التحكم بالدخول والبصمة',
                        'name_en' => 'Access Control & Biometrics',
                        'icon' => 'fingerprint',
                        'description' => 'أجهزة البصمة، التعرف على الوجه، قارئات البطاقات والتحكم بالأبواب والبوابات.',
                        'description_en' => 'Biometrics, facial recognition, card readers, door control and gates.',
                        'details' => [
                            ['أجهزة البصمة', 'Fingerprint devices'],
                            ['التعرف على الوجه', 'Facial recognition'],
                            ['قارئات البطاقات', 'Card readers'],
                            ['التحكم بالأبواب', 'Door control'],
                            ['البوابات الإلكترونية', 'Electronic gates'],
                            ['الحضور والانصراف', 'Attendance & absence'],
                        ],
                    ],
                    'alarm' => [
                        'name' => 'أنظمة الإنذار ضد السرقة والاقتحام',
                        'name_en' => 'Burglar & Intrusion Alarms',
                        'icon' => 'alarm',
                        'description' => 'حساسات الحركة والأبواب، لوحات التحكم، الإنذار الصوتي والكشف عن الاقتحام.',
                        'description_en' => 'Motion and door sensors, control panels, sirens and intrusion detection.',
                        'details' => [
                            ['حساسات الحركة', 'Motion sensors'],
                            ['حساسات الأبواب والنوافذ', 'Door & window sensors'],
                            ['لوحات التحكم', 'Control panels'],
                            ['الإنذار الصوتي', 'Siren alarms'],
                            ['كشف الاقتحام', 'Intrusion detection'],
                            ['التنبيه عن بعد', 'Remote alerts'],
                        ],
                    ],
                    'perimeter' => [
                        'name' => 'أنظمة حماية المحيط والمنشآت',
                        'name_en' => 'Perimeter & Facility Protection',
                        'icon' => 'fence',
                        'description' => 'الحواجز الأمنية، البوابات، الحواجز المرورية وكشف التسلل المحيطي.',
                        'description_en' => 'Barriers, gates, bollards and perimeter intrusion detection.',
                        'details' => [
                            ['الحواجز الأمنية', 'Security barriers'],
                            ['البوابات', 'Gates'],
                            ['الحواجز المرورية', 'Traffic bollards'],
                            ['كشف التسلل المحيطي', 'Perimeter intrusion detection'],
                            ['حماية الأسوار', 'Fence protection'],
                            ['أجهزة الفحص الأمني', 'Security screening devices'],
                        ],
                    ],
                    'guarding' => [
                        'name' => 'خدمات الحراسة والأمن الخاص',
                        'name_en' => 'Guarding & Private Security',
                        'icon' => 'security',
                        'description' => 'حراسة المنشآت، الحراسة التجارية، الحماية الخاصة وتأمين الفعاليات.',
                        'description_en' => 'Facility guarding, commercial guarding, close protection and event security.',
                        'details' => [
                            ['حراسة المنشآت', 'Facility guarding'],
                            ['الحراسة التجارية', 'Commercial guarding'],
                            ['الحماية الخاصة', 'Close protection'],
                            ['تأمين الفعاليات', 'Event security'],
                            ['الدوريات الأمنية', 'Security patrols'],
                        ],
                    ],
                    'locks' => [
                        'name' => 'الأقفال والخزائن وأنظمة الحماية',
                        'name_en' => 'Locks, Safes & Protection Systems',
                        'icon' => 'lock',
                        'description' => 'الأقفال الذكية، الخزائن الأمنية، خزائن المستندات والأقفال الإلكترونية.',
                        'description_en' => 'Smart locks, security safes, document safes and electronic locking.',
                        'details' => [
                            ['الأقفال الذكية', 'Smart locks'],
                            ['الخزائن الأمنية', 'Security safes'],
                            ['خزائن المستندات', 'Document safes'],
                            ['الأقفال الإلكترونية', 'Electronic locks'],
                            ['إدارة المفاتيح', 'Key management'],
                            ['أبواب الحماية', 'Protection doors'],
                        ],
                    ],
                    'control_room' => [
                        'name' => 'غرف التحكم والمراقبة الأمنية',
                        'name_en' => 'Control Rooms & Monitoring',
                        'icon' => 'tv',
                        'description' => 'شاشات المراقبة، وحدات التحكم، عرض الفيديو والمراقبة المركزية.',
                        'description_en' => 'Monitoring screens, control units, video display and centralised monitoring.',
                        'details' => [
                            ['شاشات المراقبة', 'Monitoring screens'],
                            ['وحدات التحكم', 'Control units'],
                            ['عرض الفيديو', 'Video display'],
                            ['المراقبة المركزية', 'Centralised monitoring'],
                            ['أثاث غرف التحكم', 'Control room furniture'],
                            ['VMS', 'VMS'],
                        ],
                    ],
                    'visitors' => [
                        'name' => 'إدارة الزوار والتحقق من الهوية',
                        'name_en' => 'Visitor Management & Identity Verification',
                        'icon' => 'badge',
                        'description' => 'تسجيل الزوار، بطاقات الزوار، التحقق من الهوية وتسجيل المركبات.',
                        'description_en' => 'Visitor registration, visitor badges, identity verification and vehicle logging.',
                        'details' => [
                            ['تسجيل الزوار', 'Visitor registration'],
                            ['بطاقات الزوار', 'Visitor badges'],
                            ['التحقق من الهوية', 'Identity verification'],
                            ['دخول المقاولين', 'Contractor access'],
                            ['تسجيل المركبات', 'Vehicle registration'],
                            ['استقبال الزوار الذكي', 'Smart visitor reception'],
                        ],
                    ],
                ],
            ],

            // ------------------------------------------------------------------
            'safety' => [
                'name' => 'السلامة والحماية',
                'name_en' => 'Safety & Protection',
                'icon' => 'local_fire_department',
                'description' => 'الوقاية من الحرائق، أنظمة الإنذار، معدات الوقاية الشخصية، الإنقاذ والإسعافات الأولية.',
                'description_en' => 'Fire prevention, alarm systems, personal protective equipment, rescue and first aid.',
                'categories' => [
                    'fire_extinguish' => [
                        'name' => 'مكافحة الحرائق',
                        'name_en' => 'Fire Fighting',
                        'icon' => 'local_fire_department',
                        'description' => 'طفايات الحريق، الإطفاء الآلي، مضخات الحريق وخراطيم الإطفاء.',
                        'description_en' => 'Extinguishers, automatic suppression, fire pumps and hoses.',
                        'details' => [
                            ['طفايات الحريق', 'Fire extinguishers'],
                            ['الإطفاء الآلي', 'Automatic suppression'],
                            ['مضخات الحريق', 'Fire pumps'],
                            ['خراطيم الإطفاء', 'Fire hoses'],
                            ['خزائن الحريق', 'Fire cabinets'],
                            ['الإطفاء بالغاز', 'Gas suppression'],
                            ['معدات رجال الإطفاء', 'Firefighter equipment'],
                        ],
                    ],
                    'fire_alarm' => [
                        'name' => 'أنظمة إنذار وكشف الحريق',
                        'name_en' => 'Fire Alarm & Detection',
                        'icon' => 'alarm',
                        'description' => 'كواشف الدخان والحرارة والغاز، لوحات الإنذار والإنذار الصوتي والضوئي.',
                        'description_en' => 'Smoke, heat and gas detectors, panels, and audible/visual alarms.',
                        'details' => [
                            ['كواشف الدخان', 'Smoke detectors'],
                            ['كواشف الحرارة', 'Heat detectors'],
                            ['كواشف الغاز', 'Gas detectors'],
                            ['لوحات إنذار الحريق', 'Fire alarm panels'],
                            ['الإنذار الصوتي والضوئي', 'Sound & light alarms'],
                            ['الإنذار الذكي', 'Smart alarms'],
                        ],
                    ],
                    'ppe' => [
                        'name' => 'معدات الوقاية الشخصية',
                        'name_en' => 'Personal Protective Equipment',
                        'icon' => 'hardware',
                        'description' => 'خوذات السلامة، أحذية السلامة، القفازات، النظارات والكمامات.',
                        'description_en' => 'Safety helmets, shoes, gloves, goggles and respiratory protection.',
                        'details' => [
                            ['خوذات السلامة', 'Safety helmets'],
                            ['أحذية السلامة', 'Safety shoes'],
                            ['القفازات', 'Gloves'],
                            ['النظارات', 'Goggles'],
                            ['الكمامات وأجهزة التنفس', 'Masks & respirators'],
                            ['الملابس الواقية', 'Protective clothing'],
                            ['واقيات السمع', 'Hearing protection'],
                            ['أحزمة الأمان', 'Safety harnesses'],
                        ],
                    ],
                    'rescue' => [
                        'name' => 'الإنقاذ والطوارئ والإخلاء',
                        'name_en' => 'Rescue, Emergency & Evacuation',
                        'icon' => 'emergency_exit',
                        'description' => 'معدات الإنقاذ، حبال الإنقاذ، معدات الأماكن المغلقة ومعدات الإخلاء.',
                        'description_en' => 'Rescue equipment, ropes, confined-space and evacuation gear.',
                        'details' => [
                            ['معدات الإنقاذ', 'Rescue equipment'],
                            ['حبال الإنقاذ', 'Rescue ropes'],
                            ['معدات الأماكن المغلقة', 'Confined-space equipment'],
                            ['معدات الإخلاء', 'Evacuation equipment'],
                            ['أجهزة التنفس المستقلة', 'Self-contained breathing apparatus'],
                            ['الإنقاذ من المرتفعات', 'High-angle rescue'],
                            ['الإنقاذ المائي', 'Water rescue'],
                        ],
                    ],
                    'occupational' => [
                        'name' => 'السلامة المهنية والصناعية',
                        'name_en' => 'Occupational & Industrial Safety',
                        'icon' => 'factory',
                        'description' => 'لوحات التحذير، حواجز السلامة، LOTO، قياس الغازات والعمل في المرتفعات.',
                        'description_en' => 'Warning signs, safety barriers, LOTO, gas measurement and working at height.',
                        'details' => [
                            ['لوحات التحذير', 'Warning signs'],
                            ['حواجز السلامة', 'Safety barriers'],
                            ['LOTO', 'LOTO'],
                            ['قياس الغازات', 'Gas measurement'],
                            ['العمل في المرتفعات', 'Working at height'],
                            ['السلامة الصناعية', 'Industrial safety'],
                            ['تقييم المخاطر المهنية', 'Occupational risk assessment'],
                        ],
                    ],
                    'first_aid' => [
                        'name' => 'الإسعافات الأولية والاستجابة للطوارئ',
                        'name_en' => 'First Aid & Emergency Response',
                        'icon' => 'medical_services',
                        'description' => 'حقائب الإسعافات، أجهزة AED، مستلزمات الإسعاف ونقلات الطوارئ.',
                        'description_en' => 'First-aid kits, AED devices, first-aid supplies and emergency stretchers.',
                        'details' => [
                            ['حقائب الإسعافات', 'First-aid kits'],
                            ['أجهزة AED', 'AED devices'],
                            ['مستلزمات الإسعاف', 'First-aid supplies'],
                            ['غسل العيون', 'Eye wash stations'],
                            ['نقلات الطوارئ', 'Emergency stretchers'],
                            ['الاستجابة للحوادث', 'Incident response'],
                        ],
                    ],
                ],
            ],
        ];

        foreach ($taxonomy as $section) {
            $sectionModel = $this->createNode($section, null, 1, Category::TYPE_SECTION);
            $order = 1;
            foreach ($section['categories'] as $category) {
                $categoryModel = $this->createNode($category, $sectionModel->id, 2, Category::TYPE_CATEGORY, $order++);
                $detailOrder = 1;
                foreach ($category['details'] as [$detailAr, $detailEn]) {
                    $this->createNode(
                        ['name' => $detailAr, 'name_en' => $detailEn, 'icon' => $category['icon']],
                        $categoryModel->id,
                        3,
                        Category::TYPE_DETAIL,
                        $detailOrder++
                    );
                }
            }
        }
    }

    private function createNode(array $data, ?int $parentId, int $level, string $type, int $sort = 0): Category
    {
        return Category::updateOrCreate(
            ['parent_id' => $parentId, 'name' => $data['name']],
            [
                'name_en' => $data['name_en'] ?? null,
                'icon' => $data['icon'] ?? 'category',
                'description' => $data['description'] ?? null,
                'description_en' => $data['description_en'] ?? null,
                'category_type' => $type,
                'level' => $level,
                'sort_order' => $sort,
                'status' => 'active',
            ],
        );
    }
}
