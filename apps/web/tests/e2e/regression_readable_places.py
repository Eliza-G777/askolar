"""A visitor and a tutor can read the public pages and their own, by day and at night, on a phone and on a computer."""
import asyncio
from readable import pages, end
asyncio.run(pages([(None, 'visitor', ['home', 'labs', 'learn', 'tutors', 'competitions', 'schools', 'books', 'about', 'help', 'look']), (None, 'visitor at the door', ['login', 'signup', 'signup-student', 'verify', 'ohms-law']),
    ('demo.tutor', 'tutor', ['dashboard', 'my/tutors', 'my/tutors/requests', 'my/tutors/courses', 'my/tutors/payments', 'my/tutors/profile'])])); end()
