
# Use official Nginx image
FROM nginx:latest

# Copy custom HTML into Nginx web directory
COPY index.html /usr/share/nginx/html/index.html

# Expose container port
EXPOSE 80

# Start Nginx in foreground
CMD ["nginx", "-g", "daemon off;"]
