type Fields = { name: string; subject: string; description: string; capacity: number };

export function GroupFields({ group, en = false }: { group?: Fields; en?: boolean }) {
  return <>
    <label>Name<input name="name" required minLength={3} maxLength={80} defaultValue={group?.name} /></label>
    <label>{en ? "Subject" : "Fach"}<input name="subject" required minLength={2} maxLength={60} defaultValue={group?.subject} /></label>
    <label>{en ? "Description" : "Beschreibung"}<textarea name="description" required minLength={10} maxLength={1000} defaultValue={group?.description} /></label>
    <label>{en ? "Participant limit" : "Teilnehmerlimit"}<input name="capacity" type="number" required min={2} max={50} defaultValue={group?.capacity ?? 6} /></label>
  </>;
}
