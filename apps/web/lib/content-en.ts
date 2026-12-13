import { pageSections } from "./content";

export const englishPages: Record<string, [string, string]> = {
  about: ["About BenConnect", "BenConnect helps people plan their studies together and find free places to learn."],
  features: ["Features", "Find or create study groups, book available rooms and manage bookings in your calendar."],
  schools: ["BenConnect for schools", "Schools can manage members and private study groups. Organizations can apply to offer free study rooms."],
  rooms: ["Free study rooms", "Find rooms offered by verified organizations, along with access instructions and available times."],
  providers: ["For room providers", "Verified organizations can offer free study rooms and check reservations by booking reference."],
  partners: ["Partners and supporters", "Meet the organizations that support BenConnect and visit their websites."],
  contact: ["Contact", "Find help with bookings, school accounts and room provider applications."],
  help: ["Help", "Open your bookings to find booking references and access instructions, or cancel future bookings."],
  news: ["News", "Schools have their own workspace for members and private study groups. Organizations can now apply to become room providers."],
  changelog: ["Changelog", "Recent changes to BenConnect."],
  privacy: ["Privacy overview", "See what information BenConnect processes for accounts, schools, room bookings and partner applications."],
  imprint: ["Legal notice", "Operator details have yet to be published for this preview."],
  terms: ["Usage guidelines", "Learn how to use study groups, study rooms and the calendar."],
  security: ["Security", "BenConnect verifies email addresses at registration and checks which information each account may access or change."],
  status: ["System status", "Current database check"],
  login: ["Sign in", "Sign in with your verified email address."],
  register: ["Create an account", "Verify your email address during registration."],
  "forgot-password": ["Reset your password", "Request a link to set a new password."],
  "reset-password": ["Set a new password", "Use at least twelve characters."],
};

const sections: Record<string, [string, string, string?][]> = {
  about: [["Learn together", "Find other learners by subject. Verified organizations provide free rooms and bookable times.", "Explore features"]],
  features: [
    ["Study groups", "Search by subject, join a group with places available, or create your own.", "Open study groups"],
    ["Study rooms and calendar", "Choose an available time in the room search. Confirmed bookings appear in your calendar and can be exported as ICS files.", "Find a room"],
    ["Schools", "School administrators manage members and create study groups visible within their school.", "About school workspaces"],
  ],
  schools: [
    ["Set up a school workspace", "Authorized representatives with a verified account can apply. BenConnect reviews the application. Once approved, the applicant can administer the workspace."],
    ["Manage members and groups", "School administrators add verified accounts by email address and manage their school's study groups. Members can open the workspace from their dashboard."],
  ],
  providers: [
    ["Apply to become a provider", "Sign in with a verified account, name your organization and describe the rooms. You can track the review in your application."],
    ["Make rooms available", "Once approved, you can add rooms, publish available times and check booking references in the provider portal."],
  ],
  partners: [
    ["Become a room provider", "If you represent an organization that can offer free study rooms, submit an application.", "Open provider application"],
    ["Find study rooms", "The room search shows available rooms, locations, capacity and access instructions.", "Find a room"],
  ],
  contact: [
    ["Access and bookings", "The help page explains how to sign in, reset a password and cancel a booking.", "Open help"],
    ["School account", "Contact your school administrator if you cannot see a school you belong to. Your school memberships appear in your dashboard.", "My schools"],
    ["Room providers", "Open the room provider area to submit an application or check its progress.", "Application and status"],
  ],
  help: [
    ["I cannot access my account", "When registering, verify your address with an email code and set a password. For subsequent sign-ins, use your address and password.", "Reset password"],
    ["I need to change a booking", "Cancel the future reservation in My bookings, then choose another available time.", "My bookings"],
    ["I cannot find my school", "Ask your school administrator to add your verified BenConnect account to the school.", "My schools"],
  ],
  news: [
    ["Private school study groups", "Members can find their schools and private groups under My schools.", "Open school workspaces"],
    ["Room provider applications", "Organizations can submit rooms for review and track their application.", "Open provider application"],
  ],
  changelog: [
    ["School workspaces and provider applications", "School memberships and private groups, plus a review and approval process for room providers."],
    ["Room bookings and availability", "Available times appear in the provider portal and room search. Confirmed bookings appear in the calendar and are confirmed by email."],
    ["Registration and sign-in", "Use an email code to verify your address when creating an account. Use your password for later sign-ins."],
  ],
  privacy: [
    ["Accounts and sessions", "Your account contains a display name, email address and password hash. A session cookie connects your browser to your account after sign-in."],
    ["Schools and bookings", "BenConnect stores school and group memberships and booking details such as the room, time and number of participants. Authorized room providers can check bookings for their own rooms by booking reference."],
    ["Emails and applications", "BenConnect emails account verification codes, requested password reset links and booking confirmations. Administrators can see the organization, description and account email address when reviewing provider applications."],
  ],
  terms: [
    ["Free study rooms", "Booking and using study rooms is free. Check the location, access instructions and capacity before visiting."],
    ["Manage bookings", "Find confirmed bookings in your dashboard. If you cannot attend, cancel the booking before it starts."],
    ["Offer rooms", "Only list rooms for an organization you represent, and only publish times when the rooms can be used."],
  ],
  security: [
    ["Account protection", "Passwords are hashed with Argon2id. You can change your password and manage active sessions in your dashboard.", "Open account settings"],
    ["Permissions", "Private school groups are visible to members of the relevant school. Room providers can check bookings for their own organization."],
  ],
};

export function englishSections(page: string) {
  return pageSections[page]?.map((section, index) => {
    const translated = sections[page]?.[index];
    if (!translated) return section;
    const [heading, text, label] = translated;
    return { heading, text, link: section.link && label ? { ...section.link, label } : undefined };
  });
}
