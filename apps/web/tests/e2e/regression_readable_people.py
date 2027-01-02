"""A student, a parent and a teacher can read their pages by day and at night, on a phone and on a computer."""
import asyncio
from readable import pages, end
asyncio.run(pages([('demo.liya', 'student', ['dashboard', 'my/labs', 'my/academy', 'my/school', 'my/challenges', 'my/tutors', 'certificates', 'profile', 'my/home/settings', 'my/home/notifications']),
    ('demo.tigist', 'parent', ['dashboard', 'my/family']), ('demo.almaz', 'teacher', ['dashboard', 'my/school/office', 'my/school/people', 'my/academy'])])); end()
