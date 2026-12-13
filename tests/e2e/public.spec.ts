import { expect, test } from "@playwright/test";

test("Startseite und öffentliche Navigation", async ({ page }) => {
  await page.goto("/");
  await expect(page.getByRole("heading", { name: "Gemeinsam lernen. Mehr erreichen." })).toBeVisible();
  await page.getByRole("link", { name: "Funktionen ansehen" }).click();
  await expect(page.getByRole("heading", { name: "Funktionen" })).toBeVisible();
});

test("Dashboard verlangt eine Anmeldung", async ({ page }) => {
  await page.goto("/dashboard");
  await expect(page).toHaveURL(/\/login$/);
});
