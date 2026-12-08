# LinkedIn post: Who is on leave today? (#QuickPMO)

Image: who-is-on-leave-today.png (1080 x 1350, rendered at 2x). Source: who-is-on-leave-today.html (open in a browser and screenshot at 1080 x 1350 to edit).
Status: approved by Deepak on 08-Dec-2026.

---

⏱️ Stand-up starts in 30 seconds. Someone asks, "Is our backend lead in today?"

And I'm stuck. 😬

😩 THE PAIN
When I started, the answer was on our HR portal. I opened the leave calendar, picked the month, clicked through, and sometimes exported it to Excel.

📂 So I moved every approved leave into my MS Project resource pool, the one file all my project plans share. Then I wrote a macro that exports the leaves to an Excel sheet.

🐢 Better, but still slow. Today it took me nearly 2 minutes of opening, scrolling and juggling to answer one simple question: "Who is on leave today?" In a stand-up, 2 minutes is a long time to keep a team waiting.

🎯 THE ACTION
I asked myself one question: what do I actually open this report for?

The answer was not "a full monthly workbook". It was three names.

🔁 So I changed the order. The macro now reads the leaves first and shows them straight away. It only builds the Excel report if I ask for it.

✅ THE SOLUTION
One click in MS Project, and a small window opens:
🔴 Who is on leave today, and when they are back
🟠 Who is out later this week
🔘 Two buttons: Export to Excel, or Close

On most days I press Close and start the stand-up. 🚀 When I need the full picture, I press Export and get the same workbook as before. 📊

🧪 Before I trusted it, it went through 55 automated checks on my own machine.

💡 The lesson for me: before you automate a report, find the one question you open it for. Answer that first.

🔓 It's open source (MIT licence), so feel free to use it, copy it and adapt it for your own resource pool:
👉 https://github.com/deepakjoseph08/pmo-productivity/tree/main/ms-project/Export-Leaves-Excel-Enhancements-Resource-Availability

🔍 The change itself, with the 55 checks:
👉 https://github.com/deepakjoseph08/pmo-productivity/pull/2

💬 What is the one question you open a report for every morning?

#QuickPMO #ProjectManagement #PMO #MSProject #Productivity #OpenSource
